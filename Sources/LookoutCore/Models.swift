import Foundation

public enum AgentKind: String, Codable, CaseIterable, Sendable, Hashable {
    case claudeCode
    case codex
    case copilotCLI

    public var displayName: String {
        switch self {
        case .claudeCode: return "Claude Code"
        case .codex: return "Codex"
        case .copilotCLI: return "GitHub Copilot CLI"
        }
    }

    public var shortName: String {
        switch self {
        case .claudeCode: return "Claude"
        case .codex: return "Codex"
        case .copilotCLI: return "Copilot"
        }
    }

    public var symbolName: String {
        switch self {
        case .claudeCode: return "sparkle"
        case .codex: return "chevron.left.forwardslash.chevron.right"
        case .copilotCLI: return "airplane"
        }
    }
}

public enum SessionStatus: String, Codable, CaseIterable, Sendable, Hashable {
    case running
    case waitingForApproval
    case done
    case error
    case idle

    public var displayName: String {
        switch self {
        case .running: return "Running"
        case .waitingForApproval: return "Waiting"
        case .done: return "Done"
        case .error: return "Error"
        case .idle: return "Idle"
        }
    }

    public var sortRank: Int {
        switch self {
        case .waitingForApproval: return 0
        case .error: return 1
        case .running: return 2
        case .idle: return 3
        case .done: return 4
        }
    }

    public var isLive: Bool {
        switch self {
        case .running, .waitingForApproval, .idle: return true
        case .done, .error: return false
        }
    }
}

public enum RiskLevel: String, Codable, CaseIterable, Sendable, Hashable {
    case safe
    case write
    case shell

    public var displayName: String {
        switch self {
        case .safe: return "Safe"
        case .write: return "Write"
        case .shell: return "Shell"
        }
    }
}

public enum ApprovalDecision: String, Codable, Sendable, Hashable {
    case allow
    case deny
}

public enum TerminalApp: String, Codable, CaseIterable, Sendable, Hashable {
    case terminal
    case iTerm2
    case ghostty
    case warp
    case cursor
    case vscode
    case wezterm
    case alacritty
    case tmux
    case unknown

    public var displayName: String {
        switch self {
        case .terminal: return "Terminal"
        case .iTerm2: return "iTerm2"
        case .ghostty: return "Ghostty"
        case .warp: return "Warp"
        case .cursor: return "Cursor"
        case .vscode: return "VS Code"
        case .wezterm: return "WezTerm"
        case .alacritty: return "Alacritty"
        case .tmux: return "tmux"
        case .unknown: return "Terminal"
        }
    }

    public var bundleIdentifier: String? {
        switch self {
        case .terminal: return "com.apple.Terminal"
        case .iTerm2: return "com.googlecode.iterm2"
        case .ghostty: return "com.mitchellh.ghostty"
        case .warp: return "dev.warp.Warp-Stable"
        case .cursor: return "com.todesktop.230313mzl4w4u92"
        case .vscode: return "com.microsoft.VSCode"
        case .wezterm: return "com.github.wez.wezterm"
        case .alacritty: return "org.alacritty"
        case .tmux, .unknown: return nil
        }
    }
}

public struct PendingApproval: Codable, Equatable, Sendable, Hashable, Identifiable {
    public var id: String
    public var toolName: String
    public var preview: String
    public var risk: RiskLevel
    public var requestedAt: Date
    public var hookAttached: Bool

    public init(
        id: String = UUID().uuidString,
        toolName: String,
        preview: String,
        risk: RiskLevel,
        requestedAt: Date = Date(),
        hookAttached: Bool = false
    ) {
        self.id = id
        self.toolName = toolName
        self.preview = preview
        self.risk = risk
        self.requestedAt = requestedAt
        self.hookAttached = hookAttached
    }
}

public struct TerminalInfo: Codable, Equatable, Sendable, Hashable {
    public var app: TerminalApp
    public var tty: String?
    public var pid: Int32?
    public var windowHint: String?
    public var tabHint: String?
    public var tmuxTarget: String?

    public init(
        app: TerminalApp,
        tty: String? = nil,
        pid: Int32? = nil,
        windowHint: String? = nil,
        tabHint: String? = nil,
        tmuxTarget: String? = nil
    ) {
        self.app = app
        self.tty = tty
        self.pid = pid
        self.windowHint = windowHint
        self.tabHint = tabHint
        self.tmuxTarget = tmuxTarget
    }
}

public struct AgentSession: Identifiable, Codable, Equatable, Sendable, Hashable {
    public var id: String
    public var agentKind: AgentKind
    public var status: SessionStatus
    public var projectName: String
    public var workingDirectory: String
    public var gitBranch: String?
    public var summary: String
    public var pendingApproval: PendingApproval?
    public var terminalInfo: TerminalInfo?
    public var startedAt: Date
    public var updatedAt: Date
    public var pid: Int32?
    public var source: SessionSource

    public init(
        id: String,
        agentKind: AgentKind,
        status: SessionStatus,
        projectName: String,
        workingDirectory: String,
        gitBranch: String? = nil,
        summary: String,
        pendingApproval: PendingApproval? = nil,
        terminalInfo: TerminalInfo? = nil,
        startedAt: Date,
        updatedAt: Date,
        pid: Int32? = nil,
        source: SessionSource = .scanner
    ) {
        self.id = id
        self.agentKind = agentKind
        self.status = status
        self.projectName = projectName
        self.workingDirectory = workingDirectory
        self.gitBranch = gitBranch
        self.summary = summary
        self.pendingApproval = pendingApproval
        self.terminalInfo = terminalInfo
        self.startedAt = startedAt
        self.updatedAt = updatedAt
        self.pid = pid
        self.source = source
    }

    public var isWaitingForApproval: Bool {
        status == .waitingForApproval && pendingApproval != nil
    }
}

public enum SessionSource: String, Codable, Sendable, Hashable {
    case scanner
    case bridge
    case demo
    case registry
}

public enum SessionEvent: Equatable, Sendable {
    case started
    case markedRunning(summary: String?)
    case requestedApproval(PendingApproval)
    case resolvedApproval(ApprovalDecision)
    case markedIdle(summary: String?)
    case finished(summary: String?)
    case failed(summary: String?)
}

public enum SessionTransitionError: Error, Equatable {
    case approvalMissing
    case alreadyFinished
}

extension AgentSession {
    public mutating func apply(_ event: SessionEvent, at date: Date = Date()) throws {
        switch event {
        case .started:
            status = .running
            pendingApproval = nil
            updatedAt = date
        case .markedRunning(let summary):
            if status == .done { throw SessionTransitionError.alreadyFinished }
            status = .running
            pendingApproval = nil
            if let summary, !summary.isEmpty { self.summary = summary }
            updatedAt = date
        case .requestedApproval(let approval):
            if status == .done { throw SessionTransitionError.alreadyFinished }
            status = .waitingForApproval
            pendingApproval = approval
            summary = "Waiting for approval: \(approval.toolName)"
            updatedAt = date
        case .resolvedApproval(let decision):
            guard pendingApproval != nil || status == .waitingForApproval else {
                throw SessionTransitionError.approvalMissing
            }
            pendingApproval = nil
            switch decision {
            case .allow:
                status = .running
                summary = "Approved — continuing"
            case .deny:
                status = .running
                summary = "Denied — agent will revise"
            }
            updatedAt = date
        case .markedIdle(let summary):
            if status == .done { throw SessionTransitionError.alreadyFinished }
            status = .idle
            pendingApproval = nil
            if let summary, !summary.isEmpty { self.summary = summary }
            updatedAt = date
        case .finished(let summary):
            status = .done
            pendingApproval = nil
            if let summary, !summary.isEmpty { self.summary = summary }
            updatedAt = date
        case .failed(let summary):
            status = .error
            pendingApproval = nil
            if let summary, !summary.isEmpty { self.summary = summary }
            updatedAt = date
        }
    }
}

public struct SessionFilter: Equatable, Sendable {
    public var agent: AgentKind?
    public var status: SessionStatus?

    public init(agent: AgentKind? = nil, status: SessionStatus? = nil) {
        self.agent = agent
        self.status = status
    }

    public static let all = SessionFilter()
}

public enum SessionOrdering {
    /// Waiting-for-approval sessions stay pinned first, then errors, running, idle, and recently done.
    public static func sorted(_ sessions: [AgentSession]) -> [AgentSession] {
        sessions.sorted { lhs, rhs in
            if lhs.status.sortRank != rhs.status.sortRank {
                return lhs.status.sortRank < rhs.status.sortRank
            }
            if lhs.updatedAt != rhs.updatedAt {
                return lhs.updatedAt > rhs.updatedAt
            }
            return lhs.projectName.localizedCaseInsensitiveCompare(rhs.projectName) == .orderedAscending
        }
    }

    public static func filtered(_ sessions: [AgentSession], by filter: SessionFilter) -> [AgentSession] {
        sessions.filter { session in
            if let agent = filter.agent, session.agentKind != agent { return false }
            if let status = filter.status, session.status != status { return false }
            return true
        }
    }

    public static func visible(_ sessions: [AgentSession], filter: SessionFilter) -> [AgentSession] {
        sorted(filtered(sessions, by: filter))
    }

    public static func approvalQueue(_ sessions: [AgentSession]) -> [AgentSession] {
        sorted(sessions.filter(\.isWaitingForApproval))
    }

    public static func grouped(_ sessions: [AgentSession]) -> [(SessionStatus, [AgentSession])] {
        let ordered = sorted(sessions)
        var groups: [(SessionStatus, [AgentSession])] = []
        for status in [SessionStatus.waitingForApproval, .error, .running, .idle, .done] {
            let items = ordered.filter { $0.status == status }
            if !items.isEmpty {
                groups.append((status, items))
            }
        }
        return groups
    }

    public static func glanceableCounts(_ sessions: [AgentSession]) -> GlanceableCounts {
        GlanceableCounts(
            running: sessions.filter { $0.status == .running }.count,
            waiting: sessions.filter { $0.status == .waitingForApproval }.count,
            idle: sessions.filter { $0.status == .idle }.count,
            errors: sessions.filter { $0.status == .error }.count
        )
    }
}

public struct GlanceableCounts: Equatable, Sendable {
    public var running: Int
    public var waiting: Int
    public var idle: Int
    public var errors: Int

    public init(running: Int, waiting: Int, idle: Int, errors: Int) {
        self.running = running
        self.waiting = waiting
        self.idle = idle
        self.errors = errors
    }

    public var needsAttention: Bool { waiting > 0 || errors > 0 }
    public var isClear: Bool { running == 0 && waiting == 0 && errors == 0 }
    public var liveCount: Int { running + waiting }
}

public enum ProjectNaming {
    public static func projectName(from workingDirectory: String) -> String {
        let trimmed = workingDirectory.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        if trimmed.isEmpty { return "Unknown" }
        return URL(fileURLWithPath: workingDirectory).lastPathComponent
    }
}
