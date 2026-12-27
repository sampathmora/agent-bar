import Foundation

public final class SessionMonitor: @unchecked Sendable {
    public var onChange: (([AgentSession]) -> Void)?

    private let aggregator = SessionAggregator()
    private let inventory = ProcessInventory()
    private let claude: ClaudeCodeProvider
    private let codex: CodexProvider
    private let copilot: CopilotCLIProvider
    private let bridge = BridgeServer()
    private var timer: DispatchSourceTimer?
    private let queue = DispatchQueue(label: "app.lookout.monitor")
    private var demoMode = false
    private var demoSessions: [AgentSession] = DemoSessions.samples()

    public init() {
        self.claude = ClaudeCodeProvider(inventory: inventory)
        self.codex = CodexProvider(inventory: inventory)
        self.copilot = CopilotCLIProvider(inventory: inventory)
    }

    public func start() {
        bridge.onEvent = { [weak self] event in
            self?.handle(event: event)
        }
        do {
            try bridge.start()
        } catch {
            fputs("Lookout bridge failed to start: \(error)\n", stderr)
        }

        let timer = DispatchSource.makeTimerSource(queue: queue)
        timer.schedule(deadline: .now(), repeating: 2.0)
        timer.setEventHandler { [weak self] in
            self?.refresh()
        }
        timer.resume()
        self.timer = timer
    }

    public func stop() {
        timer?.cancel()
        timer = nil
        bridge.stop()
    }

    public func setDemoMode(_ enabled: Bool) {
        queue.async {
            self.demoMode = enabled
            if enabled {
                self.demoSessions = DemoSessions.samples()
            }
            self.publish()
        }
    }

    public func refreshNow() {
        queue.async { self.refresh() }
    }

    public func resolveApproval(session: AgentSession, decision: ApprovalDecision) {
        queue.async {
            if session.source == .demo {
                self.applyDemoDecision(session: session, decision: decision)
                self.publish()
                return
            }
            if let requestId = session.pendingApproval?.id {
                self.bridge.respond(requestId: requestId, decision: decision)
            }
            _ = self.aggregator.resolveApproval(sessionId: session.id, decision: decision)
            self.publish()
        }
    }

    public func jump(to session: AgentSession) {
        _ = TerminalJumper.jump(to: session.terminalInfo)
    }

    private func handle(event: BridgeEvent) {
        queue.async {
            var terminal: TerminalInfo?
            if let pid = event.pid {
                terminal = AncestryInspector.terminalInfo(for: pid)
                if terminal?.tty == nil { terminal?.tty = event.tty }
            } else if let tty = event.tty {
                terminal = TerminalInfo(app: .unknown, tty: tty)
            }
            self.aggregator.apply(event: event, terminal: terminal)
            self.publish()
        }
    }

    private func refresh() {
        for event in FileBridge.drainEvents() {
            aggregator.apply(event: event)
        }
        for pending in FileBridge.pendingApprovals() {
            aggregator.apply(event: pending)
        }

        if demoMode {
            publish()
            return
        }

        let context = inventory.snapshot()
        var sessions: [AgentSession] = []
        sessions.append(contentsOf: claude.discover(in: context))
        sessions.append(contentsOf: codex.discover(in: context))
        sessions.append(contentsOf: copilot.discover(in: context))
        aggregator.replaceScanned(sessions)
        publish()
    }

    private func applyDemoDecision(session: AgentSession, decision: ApprovalDecision) {
        guard let index = demoSessions.firstIndex(where: { $0.id == session.id }) else { return }
        try? demoSessions[index].apply(.resolvedApproval(decision))
        if decision == .allow {
            demoSessions[index].summary = "Approved from Lookout — continuing"
        } else {
            demoSessions[index].summary = "Denied from Lookout — waiting for a revised plan"
        }
    }

    private func publish() {
        let sessions = demoMode ? SessionOrdering.sorted(demoSessions) : aggregator.snapshot()
        onChange?(sessions)
    }
}
