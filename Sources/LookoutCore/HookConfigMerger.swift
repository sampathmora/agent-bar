import Foundation

public enum HookConfigMerger {
    public static let marker = "agent-bridge hook"
    public static let permissionTimeoutSeconds = 540
    public static let observeTimeoutSeconds = 15

    public static let managedEvents: [String] = [
        "SessionStart",
        "PreToolUse",
        "PermissionRequest",
        "PostToolUse",
        "Notification",
        "Stop",
        "SessionEnd"
    ]

    public static func isLookoutHook(_ hook: [String: Any]) -> Bool {
        guard let command = hook["command"] as? String else { return false }
        return (command.contains("agent-bridge") && command.contains("hook"))
            || command.contains("/Lookout/bin/agent-bridge")
    }

    public static func install(into settings: [String: Any], bridgeCommand: String) -> [String: Any] {
        var next = settings
        var hooks = (next["hooks"] as? [String: Any]) ?? [:]

        for event in managedEvents {
            var groups = (hooks[event] as? [[String: Any]]) ?? []
            groups = stripLookout(from: groups)
            groups.append(makeGroup(event: event, bridgeCommand: bridgeCommand))
            hooks[event] = groups
        }

        next["hooks"] = hooks
        return next
    }

    public static func uninstall(from settings: [String: Any]) -> [String: Any] {
        var next = settings
        guard var hooks = next["hooks"] as? [String: Any] else { return next }

        for event in Array(hooks.keys) {
            guard let groups = hooks[event] as? [[String: Any]] else { continue }
            let cleaned = stripLookout(from: groups)
            if cleaned.isEmpty {
                hooks.removeValue(forKey: event)
            } else {
                hooks[event] = cleaned
            }
        }

        if hooks.isEmpty {
            next.removeValue(forKey: "hooks")
        } else {
            next["hooks"] = hooks
        }
        return next
    }

    public static func isInstalled(in settings: [String: Any]) -> Bool {
        guard let hooks = settings["hooks"] as? [String: Any] else { return false }
        for event in managedEvents {
            guard let groups = hooks[event] as? [[String: Any]] else { return false }
            let found = groups.contains { group in
                let inner = (group["hooks"] as? [[String: Any]]) ?? []
                return inner.contains(where: isLookoutHook)
            }
            if !found { return false }
        }
        return true
    }

    public static func previewJSON(bridgeCommand: String) -> String {
        let installed = install(into: [:], bridgeCommand: bridgeCommand)
        return prettyJSON(installed) ?? "{}"
    }

    public static func prettyJSON(_ object: Any) -> String? {
        guard JSONSerialization.isValidJSONObject(object),
              let data = try? JSONSerialization.data(withJSONObject: object, options: [.prettyPrinted, .sortedKeys]),
              let string = String(data: data, encoding: .utf8) else {
            return nil
        }
        return string
    }

    public static func parseSettings(_ data: Data) throws -> [String: Any] {
        if data.isEmpty { return [:] }
        let object = try JSONSerialization.jsonObject(with: data)
        return (object as? [String: Any]) ?? [:]
    }

    public static func serializeSettings(_ settings: [String: Any]) throws -> Data {
        try JSONSerialization.data(withJSONObject: settings, options: [.prettyPrinted, .sortedKeys])
    }

    private static func stripLookout(from groups: [[String: Any]]) -> [[String: Any]] {
        groups.compactMap { group in
            var next = group
            let inner = (group["hooks"] as? [[String: Any]]) ?? []
            let kept = inner.filter { !isLookoutHook($0) }
            if kept.isEmpty { return nil }
            next["hooks"] = kept
            return next
        }
    }

    private static func makeGroup(event: String, bridgeCommand: String) -> [String: Any] {
        let timeout = event == "PermissionRequest" ? permissionTimeoutSeconds : observeTimeoutSeconds
        var hook: [String: Any] = [
            "type": "command",
            "command": bridgeCommand,
            "timeout": timeout
        ]
        if event == "PermissionRequest" {
            hook["statusMessage"] = "Lookout is waiting for approval"
        }
        var group: [String: Any] = [
            "hooks": [hook]
        ]
        if event == "Notification" {
            group["matcher"] = "permission_prompt|idle_prompt|agent_needs_input|agent_completed"
        } else if event != "SessionStart" && event != "Stop" && event != "SessionEnd" {
            group["matcher"] = ""
        }
        return group
    }
}
