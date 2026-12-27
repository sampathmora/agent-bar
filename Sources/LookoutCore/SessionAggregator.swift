import Foundation

public final class SessionAggregator: @unchecked Sendable {
    private let lock = NSLock()
    private var scanned: [String: AgentSession] = [:]
    private var bridged: [String: AgentSession] = [:]
    private var recentlyFinished: [String: AgentSession] = [:]
    private let finishedTTL: TimeInterval

    public init(finishedTTL: TimeInterval = 15 * 60) {
        self.finishedTTL = finishedTTL
    }

    public func replaceScanned(_ sessions: [AgentSession]) {
        lock.lock()
        defer { lock.unlock() }
        var next: [String: AgentSession] = [:]
        for session in sessions {
            next[session.id] = session
        }
        let previousLive = scanned.filter { $0.value.status.isLive }
        scanned = next
        let liveIDs = Set(sessions.map(\.id)).union(bridged.keys)
        let now = Date()
        for (id, session) in previousLive where !liveIDs.contains(id) {
            var finished = session
            finished.status = .done
            finished.pendingApproval = nil
            finished.summary = session.summary.isEmpty ? "Session ended" : session.summary
            finished.updatedAt = now
            recentlyFinished[id] = finished
        }
        pruneFinished(now: now)
    }

    public func apply(event: BridgeEvent, terminal: TerminalInfo? = nil) {
        lock.lock()
        defer { lock.unlock() }
        var session = bridged[event.sessionId] ?? scanned[event.sessionId] ?? AgentSession(
            id: event.sessionId,
            agentKind: event.agentKind,
            status: .running,
            projectName: ProjectNaming.projectName(from: event.workingDirectory ?? ""),
            workingDirectory: event.workingDirectory ?? "",
            gitBranch: event.gitBranch,
            summary: event.summary ?? "Session started",
            terminalInfo: terminal,
            startedAt: event.timestamp,
            updatedAt: event.timestamp,
            pid: event.pid,
            source: .bridge
        )

        if let cwd = event.workingDirectory, !cwd.isEmpty {
            session.workingDirectory = cwd
            session.projectName = ProjectNaming.projectName(from: cwd)
        }
        if let branch = event.gitBranch { session.gitBranch = branch }
        if let pid = event.pid { session.pid = pid }
        if let terminal { session.terminalInfo = terminal }
        session.source = .bridge
        session.agentKind = event.agentKind

        do {
            switch event.kind {
            case .sessionStart:
                try session.apply(.started, at: event.timestamp)
                session.summary = event.summary ?? "Session started"
            case .running:
                try session.apply(.markedRunning(summary: event.summary), at: event.timestamp)
            case .approvalRequest:
                let tool = event.toolName ?? "tool"
                let preview = event.preview ?? tool
                let approval = PendingApproval(
                    id: event.requestId ?? UUID().uuidString,
                    toolName: tool,
                    preview: preview,
                    risk: event.risk ?? RiskClassifier.classify(toolName: tool, preview: preview),
                    requestedAt: event.timestamp,
                    hookAttached: true
                )
                try session.apply(.requestedApproval(approval), at: event.timestamp)
            case .approvalResponse:
                if let decision = event.decision {
                    try session.apply(.resolvedApproval(decision), at: event.timestamp)
                }
            case .sessionDone:
                try session.apply(.finished(summary: event.summary), at: event.timestamp)
                recentlyFinished[session.id] = session
            case .idle:
                try session.apply(.markedIdle(summary: event.summary), at: event.timestamp)
            case .error:
                try session.apply(.failed(summary: event.summary), at: event.timestamp)
            }
        } catch {
            session.updatedAt = event.timestamp
        }

        bridged[session.id] = session
        if session.status == .done || session.status == .error {
            recentlyFinished[session.id] = session
        }
    }

    public func resolveApproval(sessionId: String, decision: ApprovalDecision) -> PendingApproval? {
        lock.lock()
        defer { lock.unlock() }
        guard var session = bridged[sessionId] ?? scanned[sessionId] else { return nil }
        let pending = session.pendingApproval
        try? session.apply(.resolvedApproval(decision))
        bridged[sessionId] = session
        scanned[sessionId] = session
        return pending
    }

    public func snapshot(now: Date = Date()) -> [AgentSession] {
        lock.lock()
        defer { lock.unlock() }
        pruneFinished(now: now)
        var merged: [String: AgentSession] = scanned
        for (id, session) in bridged {
            if let existing = merged[id] {
                merged[id] = merge(scanned: existing, bridged: session)
            } else if session.status.isLive || recentlyFinished[id] != nil {
                merged[id] = session
            } else {
                merged[id] = session
            }
        }
        for (id, session) in recentlyFinished where merged[id] == nil {
            merged[id] = session
        }
        // Drop scanned sessions whose PID died unless the bridge still considers them live.
        merged = merged.filter { _, session in
            if session.source == .demo { return true }
            if session.status == .done || session.status == .error { return true }
            if let pid = session.pid, !ProcessLiveness.isAlive(pid), session.source != .bridge {
                return false
            }
            return true
        }
        return SessionOrdering.sorted(Array(merged.values))
    }

    public func resetBridge() {
        lock.lock()
        bridged.removeAll()
        lock.unlock()
    }

    private func merge(scanned: AgentSession, bridged: AgentSession) -> AgentSession {
        var result = scanned
        result.source = .bridge
        if bridged.updatedAt >= scanned.updatedAt {
            result.status = bridged.status
            result.pendingApproval = bridged.pendingApproval
            result.summary = bridged.summary
            result.updatedAt = bridged.updatedAt
        }
        if result.workingDirectory.isEmpty { result.workingDirectory = bridged.workingDirectory }
        if result.gitBranch == nil { result.gitBranch = bridged.gitBranch }
        if result.terminalInfo == nil { result.terminalInfo = bridged.terminalInfo }
        if result.pid == nil { result.pid = bridged.pid }
        return result
    }

    private func pruneFinished(now: Date) {
        recentlyFinished = recentlyFinished.filter { now.timeIntervalSince($0.value.updatedAt) < finishedTTL }
        bridged = bridged.filter { _, session in
            if session.status.isLive { return true }
            return now.timeIntervalSince(session.updatedAt) < finishedTTL
        }
    }
}
