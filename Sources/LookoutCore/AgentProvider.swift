import Foundation

public protocol AgentProvider: Sendable {
    var kind: AgentKind { get }
    func discoverSessions() async -> [AgentSession]
}

public struct ScanContext: Sendable {
    public var processes: [ProcessRecord]
    public var table: [Int32: ProcessRecord]
    public var tmuxPanes: [String: String]
    public var now: Date

    public init(processes: [ProcessRecord], tmuxPanes: [String: String] = [:], now: Date = Date()) {
        self.processes = processes
        self.table = ProcessTableParser.index(byPID: processes)
        self.tmuxPanes = tmuxPanes
        self.now = now
    }
}

public final class ProcessInventory: @unchecked Sendable {
    private let runner: CommandRunning

    public init(runner: CommandRunning = SystemCommandRunner()) {
        self.runner = runner
    }

    public func snapshot() -> ScanContext {
        let ps = runner.run("/bin/ps", arguments: ["-axo", "pid=,ppid=,tty=,comm=,args="], timeout: 2.0)
        let processes = ProcessTableParser.parse(ps.stdout)
        var tmux: [String: String] = [:]
        let tmuxResult = runner.run("/usr/bin/env", arguments: ["tmux", "list-panes", "-a", "-F", "#{pane_tty} #{session_name}:#{window_index}.#{pane_index}"], timeout: 1.0)
        if tmuxResult.succeeded {
            tmux = TerminalDetector.parseTmuxPanes(tmuxResult.stdout)
        }
        return ScanContext(processes: processes, tmuxPanes: tmux)
    }

    public func workingDirectory(pid: Int32) -> String? {
        let result = runner.run("/usr/sbin/lsof", arguments: ["-a", "-p", "\(pid)", "-d", "cwd", "-Fn"], timeout: 1.0)
        return LsofCwdParser.parse(result.stdout)
    }
}

public struct ClaudeCodeProvider: AgentProvider {
    public let kind: AgentKind = .claudeCode
    private let inventory: ProcessInventory

    public init(inventory: ProcessInventory = ProcessInventory()) {
        self.inventory = inventory
    }

    public func discoverSessions() async -> [AgentSession] {
        discover(in: inventory.snapshot())
    }

    public func discover(in context: ScanContext) -> [AgentSession] {
        var sessions: [AgentSession] = []
        var seenPIDs: Set<Int32> = []

        let registry = loadRegistry()
        for entry in registry {
            guard ProcessLiveness.isAlive(entry.pid) else { continue }
            if let kind = entry.kind, kind != "interactive" && kind != "bg" { continue }
            seenPIDs.insert(entry.pid)
            sessions.append(makeSession(from: entry, context: context))
        }

        for record in context.processes {
            guard AgentProcessMatcher.kind(for: record) == .claudeCode else { continue }
            guard !AgentProcessMatcher.isHelperProcess(record) else { continue }
            guard !seenPIDs.contains(record.pid) else { continue }
            seenPIDs.insert(record.pid)
            sessions.append(makeSession(from: record, context: context, status: .running, summary: "Claude Code session"))
        }
        return sessions
    }

    private func loadRegistry() -> [ClaudeRegistryParser.Entry] {
        let directory = AppPaths.claudeSessionsDirectory
        guard let files = try? FileManager.default.contentsOfDirectory(at: directory, includingPropertiesForKeys: nil) else {
            return []
        }
        return files.compactMap { url in
            guard url.pathExtension == "json", let data = try? Data(contentsOf: url) else { return nil }
            return ClaudeRegistryParser.parse(data)
        }
    }

    private func makeSession(from entry: ClaudeRegistryParser.Entry, context: ScanContext) -> AgentSession {
        let record = context.table[entry.pid]
        let tty = record?.tty
        let ancestry = ProcessTableParser.ancestors(of: entry.pid, in: context.table)
        let tmuxTarget = tty.flatMap { context.tmuxPanes[$0] }
        let terminal = TerminalDetector.detect(ancestry: ancestry, tty: tty, tmuxTarget: tmuxTarget)
        let status = ClaudeRegistryParser.sessionStatus(from: entry.status)
        var approval: PendingApproval?
        if status == .waitingForApproval {
            let tool = toolName(fromWaiting: entry.waitingFor)
            let preview = entry.waitingFor ?? "Permission requested"
            approval = PendingApproval(
                id: "claude-\(entry.sessionId)",
                toolName: tool,
                preview: preview,
                risk: RiskClassifier.classify(toolName: tool, preview: preview),
                requestedAt: entry.updatedAt ?? context.now,
                hookAttached: false
            )
        }
        let cwd = entry.cwd.isEmpty ? (inventory.workingDirectory(pid: entry.pid) ?? "") : entry.cwd
        return AgentSession(
            id: entry.sessionId,
            agentKind: .claudeCode,
            status: status,
            projectName: entry.name ?? ProjectNaming.projectName(from: cwd),
            workingDirectory: cwd,
            gitBranch: GitBranchReader.branch(at: cwd),
            summary: summary(for: status, waitingFor: entry.waitingFor),
            pendingApproval: approval,
            terminalInfo: terminal,
            startedAt: entry.startedAt ?? context.now,
            updatedAt: entry.updatedAt ?? context.now,
            pid: entry.pid,
            source: .registry
        )
    }

    private func makeSession(from record: ProcessRecord, context: ScanContext, status: SessionStatus, summary: String) -> AgentSession {
        let cwd = inventory.workingDirectory(pid: record.pid) ?? ""
        let ancestry = ProcessTableParser.ancestors(of: record.pid, in: context.table)
        let tmuxTarget = record.tty.flatMap { context.tmuxPanes[$0] }
        return AgentSession(
            id: "claude-pid-\(record.pid)",
            agentKind: .claudeCode,
            status: status,
            projectName: ProjectNaming.projectName(from: cwd),
            workingDirectory: cwd,
            gitBranch: GitBranchReader.branch(at: cwd),
            summary: summary,
            terminalInfo: TerminalDetector.detect(ancestry: ancestry, tty: record.tty, tmuxTarget: tmuxTarget),
            startedAt: context.now,
            updatedAt: context.now,
            pid: record.pid,
            source: .scanner
        )
    }

    private func summary(for status: SessionStatus, waitingFor: String?) -> String {
        switch status {
        case .waitingForApproval:
            return waitingFor.map { "Waiting for \($0)" } ?? "Waiting for approval"
        case .idle:
            return "Idle — waiting for the next prompt"
        case .running:
            return "Working"
        default:
            return status.displayName
        }
    }

    private func toolName(fromWaiting waiting: String?) -> String {
        guard let waiting else { return "tool" }
        let parts = waiting.split(separator: " ")
        if parts.count >= 2, parts[0].lowercased() == "approve" {
            return String(parts[1])
        }
        return waiting
    }
}

public struct CodexProvider: AgentProvider {
    public let kind: AgentKind = .codex
    private let inventory: ProcessInventory

    public init(inventory: ProcessInventory = ProcessInventory()) {
        self.inventory = inventory
    }

    public func discoverSessions() async -> [AgentSession] {
        discover(in: inventory.snapshot())
    }

    public func discover(in context: ScanContext) -> [AgentSession] {
        let records = context.processes.filter {
            AgentProcessMatcher.kind(for: $0) == .codex && !AgentProcessMatcher.isHelperProcess($0)
        }
        return records.map { record in
            let cwd = inventory.workingDirectory(pid: record.pid) ?? latestRolloutCwd() ?? ""
            let ancestry = ProcessTableParser.ancestors(of: record.pid, in: context.table)
            let tmuxTarget = record.tty.flatMap { context.tmuxPanes[$0] }
            return AgentSession(
                id: "codex-pid-\(record.pid)",
                agentKind: .codex,
                status: .running,
                projectName: ProjectNaming.projectName(from: cwd),
                workingDirectory: cwd,
                gitBranch: GitBranchReader.branch(at: cwd),
                summary: "Codex session",
                terminalInfo: TerminalDetector.detect(ancestry: ancestry, tty: record.tty, tmuxTarget: tmuxTarget),
                startedAt: context.now,
                updatedAt: context.now,
                pid: record.pid,
                source: .scanner
            )
        }
    }

    private func latestRolloutCwd() -> String? {
        let sessions = AppPaths.codexHome.appendingPathComponent("sessions", isDirectory: true)
        guard let enumerator = FileManager.default.enumerator(at: sessions, includingPropertiesForKeys: [.contentModificationDateKey], options: [.skipsHiddenFiles]) else {
            return nil
        }
        var newest: (URL, Date)?
        for case let url as URL in enumerator {
            guard url.lastPathComponent.hasPrefix("rollout-"), url.pathExtension == "jsonl" else { continue }
            let date = (try? url.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? .distantPast
            if newest == nil || date > newest!.1 {
                newest = (url, date)
            }
        }
        guard let url = newest?.0, let handle = try? String(contentsOf: url, encoding: .utf8) else { return nil }
        for line in handle.split(whereSeparator: \.isNewline).prefix(12) {
            if let cwd = CodexRolloutParser.cwd(fromJSONL: String(line)) {
                return cwd
            }
        }
        return nil
    }
}

public struct CopilotCLIProvider: AgentProvider {
    public let kind: AgentKind = .copilotCLI
    private let inventory: ProcessInventory

    public init(inventory: ProcessInventory = ProcessInventory()) {
        self.inventory = inventory
    }

    public func discoverSessions() async -> [AgentSession] {
        discover(in: inventory.snapshot())
    }

    public func discover(in context: ScanContext) -> [AgentSession] {
        context.processes.compactMap { record in
            guard AgentProcessMatcher.kind(for: record) == .copilotCLI else { return nil }
            guard !AgentProcessMatcher.isHelperProcess(record) else { return nil }
            let cwd = inventory.workingDirectory(pid: record.pid) ?? ""
            let ancestry = ProcessTableParser.ancestors(of: record.pid, in: context.table)
            let tmuxTarget = record.tty.flatMap { context.tmuxPanes[$0] }
            return AgentSession(
                id: "copilot-pid-\(record.pid)",
                agentKind: .copilotCLI,
                status: .running,
                projectName: ProjectNaming.projectName(from: cwd),
                workingDirectory: cwd,
                gitBranch: GitBranchReader.branch(at: cwd),
                summary: "GitHub Copilot CLI session",
                terminalInfo: TerminalDetector.detect(ancestry: ancestry, tty: record.tty, tmuxTarget: tmuxTarget),
                startedAt: context.now,
                updatedAt: context.now,
                pid: record.pid,
                source: .scanner
            )
        }
    }
}
