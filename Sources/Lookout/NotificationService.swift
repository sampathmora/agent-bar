import Foundation
import UserNotifications
import LookoutCore

@MainActor
final class NotificationService: NSObject, UNUserNotificationCenterDelegate {
    private weak var model: AppModel?
    private let approveAction = "LOOKOUT_APPROVE"
    private let denyAction = "LOOKOUT_DENY"
    private let openAction = "LOOKOUT_OPEN"
    private let category = "LOOKOUT_APPROVAL"

    func configure(model: AppModel) {
        self.model = model
        let center = UNUserNotificationCenter.current()
        center.delegate = self
        let approve = UNNotificationAction(identifier: approveAction, title: "Approve", options: [.authenticationRequired])
        let deny = UNNotificationAction(identifier: denyAction, title: "Deny", options: [.destructive])
        let open = UNNotificationAction(identifier: openAction, title: "Open Terminal", options: [.foreground])
        let category = UNNotificationCategory(
            identifier: self.category,
            actions: [approve, deny, open],
            intentIdentifiers: [],
            options: []
        )
        center.setNotificationCategories([category])
        center.requestAuthorization(options: [.alert, .sound, .badge]) { _, _ in }
    }

    func notifyApproval(_ session: AgentSession) {
        let content = UNMutableNotificationContent()
        content.title = "\(session.agentKind.displayName) needs approval"
        content.subtitle = session.projectName
        content.body = session.pendingApproval.map { "\($0.toolName): \($0.preview)" } ?? session.summary
        content.sound = .default
        content.categoryIdentifier = category
        content.userInfo = ["sessionId": session.id]
        let request = UNNotificationRequest(identifier: "approval-\(session.id)", content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }

    func notifyFinished(_ session: AgentSession) {
        let content = UNMutableNotificationContent()
        content.title = "\(session.agentKind.displayName) finished"
        content.subtitle = session.projectName
        content.body = session.summary
        content.sound = .default
        content.userInfo = ["sessionId": session.id]
        let request = UNNotificationRequest(identifier: "done-\(session.id)-\(Int(session.updatedAt.timeIntervalSince1970))", content: content, trigger: nil)
        UNUserNotificationCenter.current().add(request)
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        didReceive response: UNNotificationResponse,
        withCompletionHandler completionHandler: @escaping () -> Void
    ) {
        let sessionId = response.notification.request.content.userInfo["sessionId"] as? String
        let action = response.actionIdentifier
        Task { @MainActor in
            guard let sessionId, let session = self.model?.sessions.first(where: { $0.id == sessionId }) else {
                completionHandler()
                return
            }
            switch action {
            case self.approveAction:
                self.model?.approve(session)
            case self.denyAction:
                self.model?.deny(session)
            case self.openAction, UNNotificationDefaultActionIdentifier:
                self.model?.openTerminal(session)
            default:
                break
            }
            completionHandler()
        }
    }

    nonisolated func userNotificationCenter(
        _ center: UNUserNotificationCenter,
        willPresent notification: UNNotification,
        withCompletionHandler completionHandler: @escaping (UNNotificationPresentationOptions) -> Void
    ) {
        completionHandler([.banner, .sound])
    }
}
