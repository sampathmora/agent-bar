import SwiftUI
import AppKit
import LookoutCore

struct PopoverView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        VStack(spacing: 0) {
            header
            Divider().opacity(0.5)
            if !model.approvalQueue.isEmpty {
                ApprovalQueueView(sessions: model.approvalQueue)
                Divider().opacity(0.5)
            }
            FilterPillsView()
            sessionList
            Divider().opacity(0.5)
            footer
        }
        .frame(width: LookoutTheme.popoverWidth, height: LookoutTheme.popoverHeight)
        .background(.ultraThinMaterial)
        .padding(.top, 2)
        .onAppear { model.refresh() }
    }

    private var header: some View {
        HStack(alignment: .center, spacing: 10) {
            Image(systemName: "binoculars.fill")
                .font(.system(size: 16, weight: .semibold))
                .foregroundStyle(.primary)
            VStack(alignment: .leading, spacing: 1) {
                Text("Lookout")
                    .font(.system(size: 15, weight: .semibold))
                Text(subtitle)
                    .font(.system(size: 11))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            if model.demoMode {
                Text("DEMO")
                    .font(.system(size: 9, weight: .bold, design: .rounded))
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(Color.orange.opacity(0.18), in: Capsule())
                    .foregroundStyle(.orange)
            }
            Button {
                model.refresh()
            } label: {
                Image(systemName: "arrow.clockwise")
            }
            .buttonStyle(.borderless)
            .help("Refresh sessions")
            .accessibilityLabel("Refresh sessions")
            SettingsLink {
                Image(systemName: "gearshape")
            }
            .buttonStyle(.borderless)
            .help("Settings")
            .accessibilityLabel("Settings")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
    }

    private var subtitle: String {
        let counts = model.counts
        if counts.waiting > 0 {
            return "\(counts.waiting) waiting · \(counts.running) running"
        }
        if counts.running > 0 {
            return "\(counts.running) running"
        }
        if model.sessions.isEmpty {
            return "No agent sessions"
        }
        return "All clear"
    }

    private var sessionList: some View {
        ScrollView {
            LazyVStack(alignment: .leading, spacing: 8) {
                if model.visibleSessions.isEmpty {
                    emptyState
                } else {
                    ForEach(Array(model.visibleSessions.enumerated()), id: \.element.id) { index, session in
                        SessionRowView(session: session, shortcutIndex: index < 9 ? index + 1 : nil)
                    }
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 10)
        }
        .frame(maxHeight: .infinity)
    }

    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: "moon.zzz")
                .font(.system(size: 22))
                .foregroundStyle(.secondary)
            Text("No matching sessions")
                .font(.system(size: 13, weight: .medium))
            Text("Start Claude Code, Codex, or Copilot CLI, or turn on Demo Mode in Settings.")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 36)
    }

    private var footer: some View {
        HStack {
            Text("⌘1–⌘9 jump to session")
                .font(.system(size: 10))
                .foregroundStyle(.tertiary)
            Spacer()
            Button("Quit") {
                NSApplication.shared.terminate(nil)
            }
            .buttonStyle(.borderless)
            .font(.system(size: 11))
            .keyboardShortcut("q")
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }
}

struct FilterPillsView: View {
    @EnvironmentObject private var model: AppModel

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                pill("All", selected: model.filter.agent == nil && model.filter.status == nil) {
                    model.filter = .all
                }
                ForEach(AgentKind.allCases, id: \.self) { kind in
                    pill(kind.shortName, selected: model.filter.agent == kind) {
                        model.filter = SessionFilter(agent: kind, status: model.filter.status)
                    }
                }
                Spacer(minLength: 0)
            }
            HStack(spacing: 6) {
                pill("Waiting", selected: model.filter.status == .waitingForApproval) {
                    toggleStatus(.waitingForApproval)
                }
                pill("Running", selected: model.filter.status == .running) {
                    toggleStatus(.running)
                }
                pill("Done", selected: model.filter.status == .done) {
                    toggleStatus(.done)
                }
                Spacer(minLength: 0)
            }
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 8)
    }

    private func toggleStatus(_ status: SessionStatus) {
        if model.filter.status == status {
            model.filter.status = nil
        } else {
            model.filter.status = status
        }
    }

    private func pill(_ title: String, selected: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 11, weight: selected ? .semibold : .medium))
                .padding(.horizontal, 9)
                .padding(.vertical, 4)
                .background(selected ? Color.primary.opacity(0.12) : Color.primary.opacity(0.05), in: Capsule())
        }
        .buttonStyle(.plain)
    }
}
