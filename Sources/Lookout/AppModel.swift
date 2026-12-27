import Foundation
import Combine
import ServiceManagement
import LookoutCore

@MainActor
final class AppModel: ObservableObject {
    @Published var sessions: [AgentSession] = []
    @Published var filter = SessionFilter.all
    @Published var demoMode: Bool {
        didSet { UserDefaults.standard.set(demoMode, forKey: Keys.demoMode) }
    }
    @Published var notificationsEnabled: Bool {
        didSet { UserDefaults.standard.set(notificationsEnabled, forKey: Keys.notifications) }
    }
    @Published var launchAtLogin: Bool {
        didSet { updateLaunchAtLogin() }
    }
    @Published var hookStatus: HookInstallStatus
    @Published var setupMessage: String?
    @Published var selectedSessionID: String?

    let monitor = SessionMonitor()
    private let installer = HookInstaller()
    private let notifications = NotificationService()
    private var knownWaiting: Set<String> = []
    private var knownDone: Set<String> = []
    private var hasReceivedSnapshot = false

    var counts: GlanceableCounts {
        SessionOrdering.glanceableCounts(sessions)
    }

    var visibleSessions: [AgentSession] {
        SessionOrdering.visible(sessions, filter: filter)
    }

    var approvalQueue: [AgentSession] {
        SessionOrdering.approvalQueue(sessions)
    }

    init() {
        let defaults = UserDefaults.standard
        if defaults.object(forKey: Keys.demoMode) == nil {
            defaults.set(true, forKey: Keys.demoMode)
        }
        self.demoMode = defaults.bool(forKey: Keys.demoMode)
        self.notificationsEnabled = defaults.object(forKey: Keys.notifications) as? Bool ?? true
        self.launchAtLogin = SMAppService.mainApp.status == .enabled
        self.hookStatus = HookInstaller().status()

        monitor.onChange = { [weak self] sessions in
            Task { @MainActor in
                self?.apply(sessions: sessions)
            }
        }
        monitor.setDemoMode(demoMode)
        monitor.start()
        notifications.configure(model: self)
        refreshHookStatus()
        installBridgeIfNeeded()
    }

    func setDemoMode(_ enabled: Bool) {
        demoMode = enabled
        monitor.setDemoMode(enabled)
    }

    func refresh() {
        monitor.refreshNow()
        refreshHookStatus()
    }

    func approve(_ session: AgentSession) {
        monitor.resolveApproval(session: session, decision: .allow)
    }

    func deny(_ session: AgentSession) {
        monitor.resolveApproval(session: session, decision: .deny)
    }

    func openTerminal(_ session: AgentSession) {
        monitor.jump(to: session)
    }

    func jumpToVisibleSession(at index: Int) {
        let items = visibleSessions
        guard items.indices.contains(index) else { return }
        selectedSessionID = items[index].id
        openTerminal(items[index])
    }

    func refreshHookStatus() {
        hookStatus = installer.status()
    }

    func installHooks() {
        do {
            try installBridgeIfNeededThrowing()
            try installer.installClaudeHooks()
            try installer.installWrappers()
            setupMessage = "Installed Claude Code hooks and shell wrappers. A backup of settings.json was saved first."
        } catch {
            setupMessage = "Install failed: \(error.localizedDescription)"
        }
        refreshHookStatus()
    }

    func uninstallHooks() {
        do {
            try installer.uninstallClaudeHooks()
            try installer.uninstallWrappers()
            setupMessage = "Removed Lookout hooks and wrappers. Your other Claude Code settings were left in place."
        } catch {
            setupMessage = "Uninstall failed: \(error.localizedDescription)"
        }
        refreshHookStatus()
    }

    private func apply(sessions: [AgentSession]) {
        let waiting = Set(sessions.filter(\.isWaitingForApproval).map(\.id))
        let done = Set(sessions.filter { $0.status == .done }.map(\.id))
        if notificationsEnabled && hasReceivedSnapshot {
            for session in sessions where session.isWaitingForApproval && !knownWaiting.contains(session.id) {
                notifications.notifyApproval(session)
            }
            for session in sessions where session.status == .done && !knownDone.contains(session.id) {
                notifications.notifyFinished(session)
            }
        }
        knownWaiting = waiting
        knownDone.formUnion(done)
        hasReceivedSnapshot = true
        self.sessions = sessions
    }

    private func installBridgeIfNeeded() {
        try? installBridgeIfNeededThrowing()
    }

    private func installBridgeIfNeededThrowing() throws {
        if let source = installer.locateBuiltBridge() {
            try installer.installBridgeBinary(from: source)
        }
    }

    private func updateLaunchAtLogin() {
        do {
            if launchAtLogin {
                try SMAppService.mainApp.register()
            } else {
                try SMAppService.mainApp.unregister()
            }
        } catch {
            setupMessage = "Launch at Login could not be updated: \(error.localizedDescription)"
        }
    }

    private enum Keys {
        static let demoMode = "lookout.demoMode"
        static let notifications = "lookout.notifications"
    }
}
