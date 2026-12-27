import SwiftUI
import LookoutCore

struct SessionRowView: View {
    @EnvironmentObject private var model: AppModel
    let session: AgentSession
    let shortcutIndex: Int?

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 8) {
                StatusDot(status: session.status)
                AgentChip(kind: session.agentKind)
                Text(session.projectName)
                    .font(.system(size: 13, weight: .semibold))
                    .lineLimit(1)
                Spacer()
                Text(session.status.displayName)
                    .font(.system(size: 10, weight: .semibold))
                    .foregroundStyle(LookoutTheme.statusColor(session.status))
                if let shortcutIndex {
                    Text("⌘\(shortcutIndex)")
                        .font(.system(size: 10, design: .rounded))
                        .foregroundStyle(.tertiary)
                }
            }
            Text(session.summary)
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .lineLimit(2)
            HStack(spacing: 8) {
                if let branch = session.gitBranch {
                    Label(branch, systemImage: "arrow.triangle.branch")
                }
                if let terminal = session.terminalInfo {
                    Label(terminal.app.displayName, systemImage: "terminal")
                    if let tty = terminal.tty {
                        Text(tty.replacingOccurrences(of: "/dev/", with: ""))
                    }
                }
                Spacer()
                Text(relativeTime(session.updatedAt))
            }
            .font(.system(size: 10))
            .foregroundStyle(.tertiary)
            .labelStyle(.titleAndIcon)
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 10, style: .continuous)
                .fill(model.selectedSessionID == session.id ? Color.primary.opacity(0.08) : Color.primary.opacity(0.04))
        )
        .contentShape(Rectangle())
        .onTapGesture {
            model.selectedSessionID = session.id
            model.openTerminal(session)
        }
        .modifier(SessionShortcutModifier(index: shortcutIndex, session: session))
        .contextMenu {
            Button("Open Terminal") { model.openTerminal(session) }
            if session.isWaitingForApproval {
                Button("Approve") { model.approve(session) }
                Button("Deny") { model.deny(session) }
            }
        }
    }

    private func relativeTime(_ date: Date) -> String {
        let formatter = RelativeDateTimeFormatter()
        formatter.unitsStyle = .abbreviated
        return formatter.localizedString(for: date, relativeTo: Date())
    }
}

private struct SessionShortcutModifier: ViewModifier {
    @EnvironmentObject private var model: AppModel
    let index: Int?
    let session: AgentSession

    func body(content: Content) -> some View {
        if let index, let character = shortcutCharacter(index) {
            content.background(
                Button("") {
                    model.selectedSessionID = session.id
                    model.openTerminal(session)
                }
                .keyboardShortcut(KeyEquivalent(character), modifiers: .command)
                .opacity(0)
                .frame(width: 0, height: 0)
            )
        } else {
            content
        }
    }

    private func shortcutCharacter(_ index: Int) -> Character? {
        guard (1...9).contains(index) else { return nil }
        return Character("\(index)")
    }
}
