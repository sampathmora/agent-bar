import XCTest
@testable import LookoutCore

final class ProcessParsingTests: XCTestCase {
    func testParsePSLineWithArgs() {
        let line = "  4242  4200 ttys003  claude           claude --resume"
        let record = ProcessTableParser.parseLine(line)
        XCTAssertEqual(record?.pid, 4242)
        XCTAssertEqual(record?.ppid, 4200)
        XCTAssertEqual(record?.tty, "/dev/ttys003")
        XCTAssertEqual(record?.executableName, "claude")
        XCTAssertEqual(record?.args, "claude --resume")
    }

    func testUnknownTTYBecomesNil() {
        let record = ProcessTableParser.parseLine("10 1 ?? launchd launchd")
        XCTAssertNil(record?.tty)
    }

    func testAncestorWalkStopsAtRoot() {
        let records = ProcessTableParser.parse("""
        10 1 ?? launchd launchd
        20 10 ttys001 iTerm2 /Applications/iTerm.app/Contents/MacOS/iTerm2
        30 20 ttys001 zsh -zsh
        40 30 ttys001 claude claude
        """)
        let table = ProcessTableParser.index(byPID: records)
        let ancestry = ProcessTableParser.ancestors(of: 40, in: table)
        XCTAssertEqual(ancestry.map(\.pid), [40, 30, 20, 10])
    }

    func testDetectsClaudeCodexAndCopilotProcesses() {
        XCTAssertEqual(
            AgentProcessMatcher.kind(for: ProcessRecord(pid: 1, ppid: 0, tty: nil, comm: "claude", args: "claude")),
            .claudeCode
        )
        XCTAssertEqual(
            AgentProcessMatcher.kind(for: ProcessRecord(pid: 2, ppid: 0, tty: nil, comm: "codex", args: "codex")),
            .codex
        )
        XCTAssertEqual(
            AgentProcessMatcher.kind(for: ProcessRecord(pid: 3, ppid: 0, tty: nil, comm: "copilot", args: "copilot")),
            .copilotCLI
        )
        XCTAssertEqual(
            AgentProcessMatcher.kind(for: ProcessRecord(pid: 4, ppid: 0, tty: nil, comm: "gh", args: "gh copilot")),
            .copilotCLI
        )
    }

    func testCodexAppServerIsTreatedAsHelper() {
        let helper = ProcessRecord(
            pid: 9,
            ppid: 8,
            tty: nil,
            comm: "codex",
            args: "codex app-server --listen unix:// --managed-daemon"
        )
        XCTAssertTrue(AgentProcessMatcher.isHelperProcess(helper))
        XCTAssertNil(AgentProcessMatcher.kind(for: helper))
    }

    func testTerminalHostDetectionFromAncestry() {
        let ancestry = [
            ProcessRecord(pid: 40, ppid: 30, tty: "/dev/ttys003", comm: "claude", args: "claude"),
            ProcessRecord(pid: 30, ppid: 20, tty: "/dev/ttys003", comm: "zsh", args: "-zsh"),
            ProcessRecord(pid: 20, ppid: 10, tty: "/dev/ttys003", comm: "iTerm2", args: "/Applications/iTerm.app/Contents/MacOS/iTerm2")
        ]
        let info = TerminalDetector.detect(ancestry: ancestry, tty: "/dev/ttys003")
        XCTAssertEqual(info.app, .iTerm2)
        XCTAssertEqual(info.tty, "/dev/ttys003")
        XCTAssertEqual(info.pid, 20)
    }

    func testDetectsGhosttyWarpCursorVSCodeWezTermAlacrittyAndTerminal() {
        XCTAssertEqual(TerminalDetector.app(forProcessName: "Ghostty"), .ghostty)
        XCTAssertEqual(TerminalDetector.app(forProcessName: "Warp"), .warp)
        XCTAssertEqual(TerminalDetector.app(forProcessName: "Cursor"), .cursor)
        XCTAssertEqual(TerminalDetector.app(forProcessName: "Code"), .vscode)
        XCTAssertEqual(TerminalDetector.app(forProcessName: "wezterm-gui"), .wezterm)
        XCTAssertEqual(TerminalDetector.app(forProcessName: "alacritty"), .alacritty)
        XCTAssertEqual(TerminalDetector.app(forProcessName: "Terminal"), .terminal)
    }

    func testTmuxPaneParsingAndJumpPlan() {
        let panes = TerminalDetector.parseTmuxPanes("/dev/ttys009 work:1.0\n")
        XCTAssertEqual(panes["/dev/ttys009"], "work:1.0")

        let info = TerminalInfo(app: .iTerm2, tty: "/dev/ttys009", tmuxTarget: "work:1.0")
        let steps = TerminalJumpPlan.steps(for: info)
        XCTAssertEqual(steps.first?.kind, .tmux)
        XCTAssertTrue(steps.contains(where: { $0.kind == .appleScript && $0.payload.contains("iTerm2") }))
    }

    func testLsofCwdParser() {
        let output = """
        p4242
        fcwd
        n/Users/sampath/Projects/lookout
        """
        XCTAssertEqual(LsofCwdParser.parse(output), "/Users/sampath/Projects/lookout")
    }

    func testClaudeRegistryParserMapsWaitingStatus() {
        let json = """
        {"pid":1324,"sessionId":"2b96cc05-8c0a-4b86-bb4e-1cac777a8241","cwd":"/tmp/api","status":"waiting","waitingFor":"approve Bash","startedAt":1788555799810,"updatedAt":1788587245699,"kind":"interactive"}
        """.data(using: .utf8)!
        let entry = ClaudeRegistryParser.parse(json)
        XCTAssertEqual(entry?.pid, 1324)
        XCTAssertEqual(entry?.cwd, "/tmp/api")
        XCTAssertEqual(ClaudeRegistryParser.sessionStatus(from: entry!.status), .waitingForApproval)
    }
}
