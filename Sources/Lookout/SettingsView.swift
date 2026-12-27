import SwiftUI
import LookoutCore

struct SettingsView: View {
    @EnvironmentObject private var model: AppModel
    @State private var tab: SettingsTab = .general

    var body: some View {
        VStack(spacing: 0) {
            Picker("", selection: $tab) {
                Text("General").tag(SettingsTab.general)
                Text("Setup & Hooks").tag(SettingsTab.setup)
            }
            .pickerStyle(.segmented)
            .padding(16)

            Divider()

            Group {
                switch tab {
                case .general:
                    general
                case .setup:
                    setup
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .frame(width: 520, height: 460)
        .onAppear { model.refreshHookStatus() }
    }

    private var general: some View {
        Form {
            Section("Monitoring") {
                Toggle("Demo Mode", isOn: Binding(
                    get: { model.demoMode },
                    set: { model.setDemoMode($0) }
                ))
                Text("Demo Mode loads realistic Claude Code, Codex, and Copilot CLI sessions so you can try approvals, filters, and jump-to-terminal immediately.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Toggle("Notifications", isOn: $model.notificationsEnabled)
                Toggle("Launch at Login", isOn: $model.launchAtLogin)
            }
            Section("Live state") {
                LabeledContent("Sessions", value: "\(model.sessions.count)")
                LabeledContent("Waiting", value: "\(model.counts.waiting)")
                LabeledContent("Running", value: "\(model.counts.running)")
                LabeledContent("Bridge", value: model.hookStatus.bridgeReachable ? "Listening" : "Not reachable")
            }
        }
        .formStyle(.grouped)
        .padding(.top, 4)
    }

    private var setup: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Setup & Hooks")
                .font(.headline)
            Text("Lookout installs a small helper at ~/Library/Application Support/Lookout/bin/agent-bridge and merges Claude Code hooks into ~/.claude/settings.json. Existing hooks stay in place, and a backup is written before every change.")
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            statusRow("Claude Code hooks", ok: model.hookStatus.claudeHooksInstalled)
            statusRow("agent-bridge helper", ok: model.hookStatus.bridgeInstalled)
            statusRow("Codex / Copilot wrappers", ok: model.hookStatus.wrappersInstalled)
            statusRow("Bridge socket", ok: model.hookStatus.bridgeReachable)

            HStack {
                Button("Install Hooks & Wrappers") { model.installHooks() }
                    .buttonStyle(.borderedProminent)
                Button("Uninstall") { model.uninstallHooks() }
                Spacer()
                Button("Refresh") { model.refreshHookStatus() }
            }

            if let message = model.setupMessage {
                Text(message)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Text("Preview")
                .font(.subheadline.weight(.semibold))
            ScrollView {
                Text(model.hookStatus.preview)
                    .font(.system(size: 11, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            .padding(8)
            .background(Color.primary.opacity(0.04), in: RoundedRectangle(cornerRadius: 8, style: .continuous))
        }
        .padding(16)
    }

    private func statusRow(_ title: String, ok: Bool) -> some View {
        HStack {
            Image(systemName: ok ? "checkmark.circle.fill" : "circle")
                .foregroundStyle(ok ? Color.green : Color.secondary)
            Text(title)
            Spacer()
            Text(ok ? "Ready" : "Not installed")
                .foregroundStyle(.secondary)
                .font(.caption)
        }
    }
}

private enum SettingsTab: Hashable {
    case general
    case setup
}
