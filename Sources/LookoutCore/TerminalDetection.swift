import Foundation

public enum TerminalDetector {
    public static func detect(ancestry: [ProcessRecord], tty: String?, tmuxTarget: String? = nil) -> TerminalInfo {
        let hostPID = ancestry.dropFirst().first(where: { record in
            app(forProcessName: record.executableName, args: record.args) != nil
        })?.pid ?? ancestry.first?.pid

        if tmuxTarget != nil || ancestry.contains(where: { $0.executableName == "tmux" || $0.args.contains("tmux") }) {
            let outer = ancestry.compactMap { record -> TerminalApp? in
                app(forProcessName: record.executableName, args: record.args)
            }.first { $0 != .tmux } ?? .tmux
            return TerminalInfo(
                app: outer == .unknown ? .tmux : outer,
                tty: tty,
                pid: hostPID,
                windowHint: tmuxTarget,
                tabHint: tty,
                tmuxTarget: tmuxTarget
            )
        }

        for record in ancestry {
            if let app = app(forProcessName: record.executableName, args: record.args) {
                return TerminalInfo(app: app, tty: tty, pid: record.pid, tabHint: tty)
            }
        }

        return TerminalInfo(app: .unknown, tty: tty, pid: ancestry.first?.pid, tabHint: tty)
    }

    public static func app(forProcessName name: String, args: String = "") -> TerminalApp? {
        let n = name.lowercased()
        let a = args.lowercased()

        if n == "tmux" || n.hasPrefix("tmux") { return .tmux }
        if n == "terminal" || a.contains("terminal.app") { return .terminal }
        if n.contains("iterm") || a.contains("iterm.app") { return .iTerm2 }
        if n.contains("ghostty") || a.contains("ghostty.app") { return .ghostty }
        if n.contains("warp") || a.contains("warp.app") { return .warp }
        if n == "cursor" || a.contains("cursor.app") { return .cursor }
        if n == "code" || n.contains("code helper") || a.contains("visual studio code") || a.contains("vscode") {
            return .vscode
        }
        if n.contains("wezterm") || a.contains("wezterm.app") { return .wezterm }
        if n.contains("alacritty") || a.contains("alacritty.app") { return .alacritty }
        if n == "login" || n == "zsh" || n == "bash" || n == "fish" || n == "sh" || n == "-zsh" || n == "-bash" {
            return nil
        }
        return nil
    }

    public static func parseTmuxPanes(_ output: String) -> [String: String] {
        var map: [String: String] = [:]
        for line in output.split(whereSeparator: \.isNewline) {
            let parts = line.split(separator: " ", maxSplits: 1).map(String.init)
            guard parts.count == 2 else { continue }
            let tty = ProcessTableParser.normalizeTTY(parts[0])
            map[tty] = parts[1]
        }
        return map
    }
}

public enum TerminalJumpPlan {
    public struct Step: Equatable, Sendable {
        public var kind: Kind
        public var payload: String

        public enum Kind: String, Sendable {
            case appleScript
            case activateBundle
            case tmux
            case shell
        }
    }

    public static func steps(for info: TerminalInfo) -> [Step] {
        var steps: [Step] = []
        if let target = info.tmuxTarget, !target.isEmpty {
            steps.append(Step(kind: .tmux, payload: target))
        }
        switch info.app {
        case .terminal:
            if let tty = info.tty {
                steps.append(Step(kind: .appleScript, payload: terminalScript(tty: tty)))
            }
            steps.append(Step(kind: .activateBundle, payload: info.app.bundleIdentifier ?? "com.apple.Terminal"))
        case .iTerm2:
            if let tty = info.tty {
                steps.append(Step(kind: .appleScript, payload: itermScript(tty: tty)))
            }
            steps.append(Step(kind: .activateBundle, payload: info.app.bundleIdentifier ?? "com.googlecode.iterm2"))
        case .ghostty, .warp, .cursor, .vscode, .wezterm, .alacritty:
            if let bundle = info.app.bundleIdentifier {
                steps.append(Step(kind: .activateBundle, payload: bundle))
            }
        case .tmux:
            steps.append(Step(kind: .activateBundle, payload: "com.apple.Terminal"))
        case .unknown:
            if let pid = info.pid {
                steps.append(Step(kind: .shell, payload: "kill -0 \(pid)"))
            }
        }
        return steps
    }

    public static func terminalScript(tty: String) -> String {
        """
        tell application "Terminal"
          activate
          repeat with w in windows
            repeat with t in tabs of w
              if tty of t is "\(escape(tty))" then
                set selected of t to true
                set index of w to 1
                return
              end if
            end repeat
          end repeat
        end tell
        """
    }

    public static func itermScript(tty: String) -> String {
        """
        tell application "iTerm2"
          activate
          repeat with w in windows
            repeat with t in tabs of w
              repeat with s in sessions of t
                if tty of s is "\(escape(tty))" then
                  select w
                  select t
                  select s
                  return
                end if
              end repeat
            end repeat
          end repeat
        end tell
        """
    }

    private static func escape(_ value: String) -> String {
        value.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
    }
}
