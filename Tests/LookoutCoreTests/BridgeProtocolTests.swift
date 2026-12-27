import XCTest
@testable import LookoutCore

final class BridgeProtocolTests: XCTestCase {
    func testEventRoundTrip() throws {
        let event = BridgeEvent(
            kind: .approvalRequest,
            sessionId: "sess-1",
            agentKind: .claudeCode,
            workingDirectory: "/tmp/lookout",
            gitBranch: "main",
            summary: "Waiting",
            toolName: "Bash",
            preview: "swift test",
            risk: .shell,
            requestId: "req-9",
            pid: 42,
            tty: "/dev/ttys003",
            timestamp: Date(timeIntervalSince1970: 1_700_000_000)
        )
        let encoded = try BridgeProtocol.encodeEvent(event)
        XCTAssertEqual(encoded.last, 0x0A)
        let decoded = try BridgeProtocol.decode(encoded)
        XCTAssertEqual(decoded.type, .event)
        XCTAssertEqual(decoded.event, event)
    }

    func testApprovalResponseRoundTrip() throws {
        let message = BridgeMessage(type: .approvalResponse, requestId: "req-9", decision: .deny)
        let encoded = try BridgeProtocol.encode(message)
        let decoded = try BridgeProtocol.decode(encoded)
        XCTAssertEqual(decoded.decision, .deny)
        XCTAssertEqual(decoded.requestId, "req-9")
    }

    func testDecodeEventLineAcceptsBareEventJSON() throws {
        let event = BridgeEvent(
            kind: .sessionStart,
            sessionId: "abc",
            agentKind: .codex,
            timestamp: Date(timeIntervalSince1970: 50)
        )
        let data = try BridgeProtocol.encoder.encode(event)
        let line = String(data: data, encoding: .utf8)!
        let decoded = try BridgeProtocol.decodeEventLine(line)
        XCTAssertEqual(decoded.sessionId, "abc")
        XCTAssertEqual(decoded.agentKind, .codex)
        XCTAssertEqual(decoded.kind, .sessionStart)
    }

    func testClaudeHookInputParsing() {
        let json = """
        {
          "session_id": "abc123",
          "cwd": "/Users/sampath/Projects/lookout",
          "hook_event_name": "PermissionRequest",
          "tool_name": "Bash",
          "tool_input": { "command": "rm -rf node_modules", "description": "Remove node_modules" }
        }
        """.data(using: .utf8)!
        let input = ClaudeHookInput.parse(json)
        XCTAssertEqual(input?.sessionId, "abc123")
        XCTAssertEqual(input?.toolName, "Bash")
        XCTAssertEqual(input?.preview, "rm -rf node_modules")
    }

    func testPermissionRequestDecisionJSON() {
        let allow = ClaudeHookDecision.permissionRequestJSON(allow: true)
        XCTAssertTrue(allow.contains("\"behavior\":\"allow\""))
        let deny = ClaudeHookDecision.permissionRequestJSON(allow: false, message: "Denied from Lookout")
        XCTAssertTrue(deny.contains("\"behavior\":\"deny\""))
        XCTAssertTrue(deny.contains("Denied from Lookout"))
    }
}

final class RiskClassifierTests: XCTestCase {
    func testReadToolsAreSafe() {
        XCTAssertEqual(RiskClassifier.classify(toolName: "Read", preview: "Sources/App.swift"), .safe)
        XCTAssertEqual(RiskClassifier.classify(toolName: "Grep", preview: "SessionStore"), .safe)
    }

    func testEditAndWriteAreWriteRisk() {
        XCTAssertEqual(RiskClassifier.classify(toolName: "Edit", preview: "Sources/App.swift"), .write)
        XCTAssertEqual(RiskClassifier.classify(toolName: "Write", preview: "README.md"), .write)
        XCTAssertEqual(RiskClassifier.classify(toolName: "apply_patch", preview: "file.swift"), .write)
    }

    func testBashIsShellRisk() {
        XCTAssertEqual(RiskClassifier.classify(toolName: "Bash", preview: "swift test"), .shell)
        XCTAssertEqual(RiskClassifier.classify(toolName: "shell", preview: "npm run build"), .shell)
    }

    func testDestructivePreviewEscalatesUnknownTools() {
        XCTAssertTrue(RiskClassifier.looksDestructive("sudo rm -rf /tmp/cache"))
        XCTAssertEqual(RiskClassifier.classify(toolName: "Read", preview: "please run rm -rf dist"), .shell)
    }

    func testPreviewPrefersCommandThenPath() {
        XCTAssertEqual(
            RiskClassifier.preview(toolName: "Bash", input: ["command": "swift test --filter Bridge"]),
            "swift test --filter Bridge"
        )
        XCTAssertEqual(
            RiskClassifier.preview(toolName: "Edit", input: ["file_path": "Sources/App.swift"]),
            "Sources/App.swift"
        )
    }
}
