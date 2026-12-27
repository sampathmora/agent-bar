import Foundation

public struct HookInstallStatus: Equatable, Sendable {
    public var claudeHooksInstalled: Bool
    public var bridgeInstalled: Bool
    public var wrappersInstalled: Bool
    public var bridgeReachable: Bool
    public var claudeSettingsPath: String
    public var preview: String

    public init(
        claudeHooksInstalled: Bool,
        bridgeInstalled: Bool,
        wrappersInstalled: Bool,
        bridgeReachable: Bool,
        claudeSettingsPath: String,
        preview: String
    ) {
        self.claudeHooksInstalled = claudeHooksInstalled
        self.bridgeInstalled = bridgeInstalled
        self.wrappersInstalled = wrappersInstalled
        self.bridgeReachable = bridgeReachable
        self.claudeSettingsPath = claudeSettingsPath
        self.preview = preview
    }
}

public final class HookInstaller: @unchecked Sendable {
    private let fileManager: FileManager

    public init(fileManager: FileManager = .default) {
        self.fileManager = fileManager
    }

    public var bridgeCommand: String {
        "\"\(AppPaths.installedBridge.path)\" hook"
    }

    public func status() -> HookInstallStatus {
        let settings = loadClaudeSettings()
        return HookInstallStatus(
            claudeHooksInstalled: HookConfigMerger.isInstalled(in: settings),
            bridgeInstalled: fileManager.isExecutableFile(atPath: AppPaths.installedBridge.path),
            wrappersInstalled: fileManager.fileExists(atPath: AppPaths.wrappersDirectory.appendingPathComponent("codex").path),
            bridgeReachable: BridgeClient().ping(),
            claudeSettingsPath: AppPaths.claudeSettings.path,
            preview: HookConfigMerger.previewJSON(bridgeCommand: bridgeCommand)
        )
    }

    public func installBridgeBinary(from source: URL) throws {
        try AppPaths.ensureSupportDirectories()
        if fileManager.fileExists(atPath: AppPaths.installedBridge.path) {
            try fileManager.removeItem(at: AppPaths.installedBridge)
        }
        try fileManager.copyItem(at: source, to: AppPaths.installedBridge)
        try fileManager.setAttributes([.posixPermissions: 0o755], ofItemAtPath: AppPaths.installedBridge.path)
    }

    public func installClaudeHooks() throws {
        try AppPaths.ensureSupportDirectories()
        try backupClaudeSettings()
        var settings = loadClaudeSettings()
        settings = HookConfigMerger.install(into: settings, bridgeCommand: bridgeCommand)
        try writeClaudeSettings(settings)
    }

    public func uninstallClaudeHooks() throws {
        try backupClaudeSettings()
        var settings = loadClaudeSettings()
        settings = HookConfigMerger.uninstall(from: settings)
        try writeClaudeSettings(settings)
    }

    public func installWrappers() throws {
        try AppPaths.ensureSupportDirectories()
        try writeWrapper(name: "codex", agent: "codex", binary: "codex")
        try writeWrapper(name: "copilot", agent: "copilotCLI", binary: "copilot")
        try writeWrapper(name: "claude", agent: "claudeCode", binary: "claude")
    }

    public func uninstallWrappers() throws {
        for name in ["codex", "copilot", "claude"] {
            let url = AppPaths.wrappersDirectory.appendingPathComponent(name)
            if fileManager.fileExists(atPath: url.path) {
                try fileManager.removeItem(at: url)
            }
        }
    }

    public func locateBuiltBridge() -> URL? {
        let candidates: [URL] = [
            Bundle.main.bundleURL.appendingPathComponent("Contents/MacOS/agent-bridge"),
            Bundle.main.bundleURL.appendingPathComponent("Contents/Helpers/agent-bridge"),
            URL(fileURLWithPath: CommandLine.arguments[0]).deletingLastPathComponent().appendingPathComponent("agent-bridge"),
            URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent(".build/debug/agent-bridge"),
            URL(fileURLWithPath: FileManager.default.currentDirectoryPath).appendingPathComponent(".build/release/agent-bridge")
        ]
        return candidates.first { fileManager.isExecutableFile(atPath: $0.path) }
    }

    private func loadClaudeSettings() -> [String: Any] {
        guard let data = try? Data(contentsOf: AppPaths.claudeSettings) else { return [:] }
        return (try? HookConfigMerger.parseSettings(data)) ?? [:]
    }

    private func writeClaudeSettings(_ settings: [String: Any]) throws {
        let directory = AppPaths.claudeSettings.deletingLastPathComponent()
        try fileManager.createDirectory(at: directory, withIntermediateDirectories: true)
        let data = try HookConfigMerger.serializeSettings(settings)
        try data.write(to: AppPaths.claudeSettings, options: .atomic)
    }

    private func backupClaudeSettings() throws {
        try AppPaths.ensureSupportDirectories()
        guard fileManager.fileExists(atPath: AppPaths.claudeSettings.path) else { return }
        let stamp = ISO8601DateFormatter().string(from: Date()).replacingOccurrences(of: ":", with: "-")
        let backup = AppPaths.backupsDirectory.appendingPathComponent("claude-settings-\(stamp).json")
        try fileManager.copyItem(at: AppPaths.claudeSettings, to: backup)
        let sidecar = AppPaths.claudeSettings.appendingPathExtension("lookout-backup")
        if fileManager.fileExists(atPath: sidecar.path) {
            try fileManager.removeItem(at: sidecar)
        }
        try fileManager.copyItem(at: AppPaths.claudeSettings, to: sidecar)
    }

    private func writeWrapper(name: String, agent: String, binary: String) throws {
        let url = AppPaths.wrappersDirectory.appendingPathComponent(name)
        let script = """
        #!/bin/bash
        # Lookout wrapper for \(binary). Emits session lifecycle events, then execs the real CLI.
        set -euo pipefail
        BRIDGE="\(AppPaths.installedBridge.path)"
        REAL="$(command -v \(binary) || true)"
        if [[ -z "${REAL}" ]]; then
          echo "Lookout wrapper: \(binary) was not found on PATH" >&2
          exit 127
        fi
        SESSION_ID="\(agent)-$$-$(date +%s)"
        if [[ -x "$BRIDGE" ]]; then
          "$BRIDGE" emit --event session_start --agent \(agent) --session "$SESSION_ID" --cwd "$PWD" --pid "$$" >/dev/null 2>&1 || true
        fi
        set +e
        "$REAL" "$@"
        STATUS=$?
        set -e
        if [[ -x "$BRIDGE" ]]; then
          if [[ $STATUS -eq 0 ]]; then
            "$BRIDGE" emit --event session_done --agent \(agent) --session "$SESSION_ID" --cwd "$PWD" --pid "$$" >/dev/null 2>&1 || true
          else
            "$BRIDGE" emit --event error --agent \(agent) --session "$SESSION_ID" --cwd "$PWD" --pid "$$" --summary "Exited with status $STATUS" >/dev/null 2>&1 || true
          fi
        fi
        exit $STATUS
        """
        try script.write(to: url, atomically: true, encoding: .utf8)
        try fileManager.setAttributes([.posixPermissions: 0o755], ofItemAtPath: url.path)
    }
}
