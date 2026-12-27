import XCTest
@testable import LookoutCore

final class HookConfigMergerTests: XCTestCase {
    func testInstallAddsManagedEventsWithoutDroppingExistingHooks() {
        let existing: [String: Any] = [
            "model": "opus",
            "hooks": [
                "PreToolUse": [
                    [
                        "matcher": "Bash",
                        "hooks": [
                            ["type": "command", "command": "echo keep-me"]
                        ]
                    ]
                ],
                "Notification": [
                    [
                        "matcher": "",
                        "hooks": [
                            ["type": "command", "command": "osascript -e 'display notification \"hi\"'"]
                        ]
                    ]
                ]
            ]
        ]

        let installed = HookConfigMerger.install(into: existing, bridgeCommand: "\"/tmp/Lookout/bin/agent-bridge\" hook")
        XCTAssertEqual(installed["model"] as? String, "opus")
        XCTAssertTrue(HookConfigMerger.isInstalled(in: installed))

        let pre = installed["hooks"] as? [String: Any]
        let groups = pre?["PreToolUse"] as? [[String: Any]]
        let commands = groups?.flatMap { ($0["hooks"] as? [[String: Any]]) ?? [] }.compactMap { $0["command"] as? String } ?? []
        XCTAssertTrue(commands.contains("echo keep-me"))
        XCTAssertTrue(commands.contains(where: { $0.contains("agent-bridge") && $0.contains("hook") }))
    }

    func testInstallIsIdempotent() {
        let first = HookConfigMerger.install(into: [:], bridgeCommand: "\"/tmp/Lookout/bin/agent-bridge\" hook")
        let second = HookConfigMerger.install(into: first, bridgeCommand: "\"/tmp/Lookout/bin/agent-bridge\" hook")
        let firstHooks = first["hooks"] as? [String: Any]
        let secondHooks = second["hooks"] as? [String: Any]
        for event in HookConfigMerger.managedEvents {
            let a = firstHooks?[event] as? [[String: Any]]
            let b = secondHooks?[event] as? [[String: Any]]
            XCTAssertEqual(a?.count, b?.count, "event \(event) should not duplicate Lookout hooks")
        }
        XCTAssertTrue(HookConfigMerger.isInstalled(in: second))
    }

    func testUninstallRemovesOnlyLookoutHooks() {
        var settings: [String: Any] = [
            "hooks": [
                "PreToolUse": [
                    [
                        "matcher": "Edit",
                        "hooks": [
                            ["type": "command", "command": "prettier --write"]
                        ]
                    ]
                ]
            ]
        ]
        settings = HookConfigMerger.install(into: settings, bridgeCommand: "\"/Users/me/Library/Application Support/Lookout/bin/agent-bridge\" hook")
        let cleaned = HookConfigMerger.uninstall(from: settings)
        XCTAssertFalse(HookConfigMerger.isInstalled(in: cleaned))

        let hooks = cleaned["hooks"] as? [String: Any]
        let groups = hooks?["PreToolUse"] as? [[String: Any]]
        let commands = groups?.flatMap { ($0["hooks"] as? [[String: Any]]) ?? [] }.compactMap { $0["command"] as? String } ?? []
        XCTAssertEqual(commands, ["prettier --write"])
        XCTAssertNil(hooks?["PermissionRequest"])
    }

    func testUninstallOnEmptySettingsIsSafe() {
        let cleaned = HookConfigMerger.uninstall(from: ["theme": "dark"])
        XCTAssertEqual(cleaned["theme"] as? String, "dark")
        XCTAssertNil(cleaned["hooks"])
    }

    func testPermissionRequestHookUsesLongTimeout() {
        let installed = HookConfigMerger.install(into: [:], bridgeCommand: "agent-bridge hook")
        let hooks = installed["hooks"] as? [String: Any]
        let groups = hooks?["PermissionRequest"] as? [[String: Any]]
        let timeout = (groups?.first?["hooks"] as? [[String: Any]])?.first?["timeout"] as? Int
        XCTAssertEqual(timeout, HookConfigMerger.permissionTimeoutSeconds)
    }
}
