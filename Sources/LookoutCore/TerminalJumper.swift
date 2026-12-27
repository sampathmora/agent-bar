import Foundation
import Darwin
#if canImport(AppKit)
import AppKit
#endif

public enum TerminalJumper {
    @discardableResult
    public static func jump(to info: TerminalInfo?) -> Bool {
        guard let info else { return false }
        var focused = false

        if let target = info.tmuxTarget, !target.isEmpty {
            focused = selectTmux(target: target) || focused
        }

        switch info.app {
        case .terminal:
            if let tty = info.tty {
                focused = runAppleScript(TerminalJumpPlan.terminalScript(tty: tty)) || focused
            }
            focused = activate(bundleIdentifier: "com.apple.Terminal") || focused
        case .iTerm2:
            if let tty = info.tty {
                focused = runAppleScript(TerminalJumpPlan.itermScript(tty: tty)) || focused
            }
            focused = activate(bundleIdentifier: "com.googlecode.iterm2") || focused
        case .ghostty, .warp, .cursor, .vscode, .wezterm, .alacritty:
            if let bundle = info.app.bundleIdentifier {
                focused = activate(bundleIdentifier: bundle) || focused
            }
        case .tmux:
            focused = activate(bundleIdentifier: "com.apple.Terminal") || focused
        case .unknown:
            break
        }

        if !focused, let pid = info.pid {
            focused = activate(pid: pid)
        }
        return focused
    }

    @discardableResult
    public static func activate(bundleIdentifier: String) -> Bool {
        #if canImport(AppKit)
        let apps = NSRunningApplication.runningApplications(withBundleIdentifier: bundleIdentifier)
        guard let app = apps.first else { return false }
        return app.activate()
        #else
        return false
        #endif
    }

    @discardableResult
    public static func activate(pid: Int32) -> Bool {
        #if canImport(AppKit)
        guard let app = NSRunningApplication(processIdentifier: pid) else { return false }
        return app.activate()
        #else
        return false
        #endif
    }

    private static func selectTmux(target: String) -> Bool {
        let runner = SystemCommandRunner()
        let select = runner.run("/usr/bin/env", arguments: ["tmux", "select-window", "-t", target], timeout: 1.0)
        _ = runner.run("/usr/bin/env", arguments: ["tmux", "select-pane", "-t", target], timeout: 1.0)
        return select.succeeded
    }

    private static func runAppleScript(_ source: String) -> Bool {
        #if canImport(AppKit)
        var error: NSDictionary?
        if let script = NSAppleScript(source: source) {
            _ = script.executeAndReturnError(&error)
            return error == nil
        }
        return false
        #else
        return false
        #endif
    }
}

public enum AncestryInspector {
    public static func currentTTY() -> String? {
        if let name = ttyname(STDIN_FILENO) {
            return String(cString: name)
        }
        if let name = ttyname(STDOUT_FILENO) {
            return String(cString: name)
        }
        return nil
    }

    public static func parentPID() -> Int32 {
        getppid()
    }

    public static func terminalInfo(for pid: Int32, runner: CommandRunning = SystemCommandRunner()) -> TerminalInfo {
        let ps = runner.run("/bin/ps", arguments: ["-axo", "pid=,ppid=,tty=,comm=,args="], timeout: 2.0)
        let table = ProcessTableParser.index(byPID: ProcessTableParser.parse(ps.stdout))
        let ancestry = ProcessTableParser.ancestors(of: pid, in: table)
        let tty = ancestry.first?.tty ?? currentTTY()
        return TerminalDetector.detect(ancestry: ancestry, tty: tty)
    }
}
