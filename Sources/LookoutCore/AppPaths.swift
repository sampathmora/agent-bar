import Foundation

public enum AppPaths {
    public static let appSupportName = "Lookout"

    public static var homeDirectory: URL {
        FileManager.default.homeDirectoryForCurrentUser
    }

    public static var applicationSupport: URL {
        homeDirectory
            .appendingPathComponent("Library/Application Support", isDirectory: true)
            .appendingPathComponent(appSupportName, isDirectory: true)
    }

    public static var socketURL: URL {
        applicationSupport.appendingPathComponent("lookout.sock")
    }

    public static var eventsDirectory: URL {
        applicationSupport.appendingPathComponent("events", isDirectory: true)
    }

    public static var pendingDirectory: URL {
        applicationSupport.appendingPathComponent("pending", isDirectory: true)
    }

    public static var decisionsDirectory: URL {
        applicationSupport.appendingPathComponent("decisions", isDirectory: true)
    }

    public static var binDirectory: URL {
        applicationSupport.appendingPathComponent("bin", isDirectory: true)
    }

    public static var installedBridge: URL {
        binDirectory.appendingPathComponent("agent-bridge")
    }

    public static var wrappersDirectory: URL {
        applicationSupport.appendingPathComponent("wrappers", isDirectory: true)
    }

    public static var backupsDirectory: URL {
        applicationSupport.appendingPathComponent("backups", isDirectory: true)
    }

    public static var claudeSettings: URL {
        homeDirectory.appendingPathComponent(".claude/settings.json")
    }

    public static var claudeSessionsDirectory: URL {
        homeDirectory.appendingPathComponent(".claude/sessions", isDirectory: true)
    }

    public static var claudeProjectsDirectory: URL {
        homeDirectory.appendingPathComponent(".claude/projects", isDirectory: true)
    }

    public static var codexHome: URL {
        if let override = ProcessInfo.processInfo.environment["CODEX_HOME"], !override.isEmpty {
            return URL(fileURLWithPath: override, isDirectory: true)
        }
        return homeDirectory.appendingPathComponent(".codex", isDirectory: true)
    }

    public static var copilotHome: URL {
        homeDirectory.appendingPathComponent(".copilot", isDirectory: true)
    }

    public static func ensureSupportDirectories() throws {
        let fm = FileManager.default
        for url in [applicationSupport, eventsDirectory, pendingDirectory, decisionsDirectory, binDirectory, wrappersDirectory, backupsDirectory] {
            try fm.createDirectory(at: url, withIntermediateDirectories: true)
        }
    }
}
