import Foundation
import LookoutCore

@main
struct AgentBridgeMain {
    static func main() {
        let args = Array(CommandLine.arguments.dropFirst())
        guard let command = args.first else {
            printUsage()
            exit(1)
        }

        switch command {
        case "hook":
            runHook()
        case "emit":
            runEmit(Array(args.dropFirst()))
        case "ping":
            exit(BridgeClient().ping() ? 0 : 1)
        case "status":
            runStatus()
        case "help", "--help", "-h":
            printUsage()
        default:
            fputs("Unknown command: \(command)\n", stderr)
            printUsage()
            exit(1)
        }
    }

    static func printUsage() {
        let text = """
        agent-bridge — Lookout IPC helper

        Usage:
          agent-bridge hook                 Read a Claude Code hook payload from stdin
          agent-bridge emit --event KIND --agent KIND --session ID [--cwd PATH] [--summary TEXT]
          agent-bridge ping                 Exit 0 if Lookout is listening
          agent-bridge status               Print bridge paths and reachability
        """
        print(text)
    }

    static func runStatus() {
        let reachable = BridgeClient().ping()
        print("socket: \(AppPaths.socketURL.path)")
        print("support: \(AppPaths.applicationSupport.path)")
        print("reachable: \(reachable)")
    }

    static func runEmit(_ args: [String]) {
        var values: [String: String] = [:]
        var index = 0
        while index < args.count {
            let key = args[index]
            if key.hasPrefix("--"), index + 1 < args.count {
                values[String(key.dropFirst(2))] = args[index + 1]
                index += 2
            } else {
                index += 1
            }
        }

        guard let eventRaw = values["event"], let kind = LifecycleEventKind(rawValue: eventRaw) else {
            fputs("emit requires --event\n", stderr)
            exit(1)
        }
        let agent = parseAgent(values["agent"] ?? "claudeCode")
        let session = values["session"] ?? "session-\(getpid())"
        let cwd = values["cwd"] ?? FileManager.default.currentDirectoryPath
        let pid = Int32(values["pid"] ?? "") ?? getppid()
        let event = BridgeEvent(
            kind: kind,
            sessionId: session,
            agentKind: agent,
            workingDirectory: cwd,
            gitBranch: GitBranchReader.branch(at: cwd),
            summary: values["summary"],
            toolName: values["tool"],
            preview: values["preview"],
            pid: pid,
            tty: AncestryInspector.currentTTY()
        )
        let ok = BridgeClient().send(event: event)
        exit(ok ? 0 : 1)
    }

    static func runHook() {
        let stdin = FileHandle.standardInput.readDataToEndOfFile()
        guard let input = ClaudeHookInput.parse(stdin) else {
            exit(0)
        }

        let pid = AncestryInspector.parentPID()
        let tty = AncestryInspector.currentTTY()
        let client = BridgeClient()
        let eventName = input.hookEventName

        switch eventName {
        case "SessionStart":
            _ = client.send(event: makeEvent(.sessionStart, input: input, pid: pid, tty: tty, summary: "Session started"))
        case "PreToolUse":
            let preview = input.preview
            let summary = "\(input.toolName ?? "Tool"): \(preview)"
            _ = client.send(event: makeEvent(.running, input: input, pid: pid, tty: tty, summary: summary, preview: preview))
        case "PostToolUse":
            _ = client.send(event: makeEvent(.running, input: input, pid: pid, tty: tty, summary: "Finished \(input.toolName ?? "tool")"))
        case "PermissionRequest":
            handlePermissionRequest(input: input, pid: pid, tty: tty, client: client)
            return
        case "Notification":
            handleNotification(input: input, pid: pid, tty: tty, client: client)
        case "Stop":
            _ = client.send(event: makeEvent(.idle, input: input, pid: pid, tty: tty, summary: "Turn complete"))
        case "SessionEnd":
            _ = client.send(event: makeEvent(.sessionDone, input: input, pid: pid, tty: tty, summary: "Session ended"))
        default:
            _ = client.send(event: makeEvent(.running, input: input, pid: pid, tty: tty, summary: eventName))
        }
        exit(0)
    }

    static func handlePermissionRequest(input: ClaudeHookInput, pid: Int32, tty: String?, client: BridgeClient) {
        let requestId = UUID().uuidString
        let preview = input.preview
        let tool = input.toolName ?? "tool"
        let risk = RiskClassifier.classify(toolName: tool, preview: preview)
        var event = makeEvent(.approvalRequest, input: input, pid: pid, tty: tty, summary: "Waiting for approval: \(tool)", preview: preview)
        event.toolName = tool
        event.risk = risk
        event.requestId = requestId

        let delivered = client.send(event: event)
        guard delivered, client.ping() || FileManager.default.fileExists(atPath: AppPaths.pendingDirectory.appendingPathComponent("\(requestId).json").path) else {
            // Lookout is not available — leave Claude's own permission prompt in place.
            exit(0)
        }

        if let decision = client.waitForApproval(requestId: requestId, timeout: TimeInterval(HookConfigMerger.permissionTimeoutSeconds)) {
            var response = makeEvent(.approvalResponse, input: input, pid: pid, tty: tty, summary: decision == .allow ? "Approved" : "Denied")
            response.requestId = requestId
            response.decision = decision
            _ = client.send(event: response)
            print(ClaudeHookDecision.permissionRequestJSON(allow: decision == .allow))
            exit(0)
        }

        // Timed out or Lookout disappeared: do not decide, so the terminal prompt remains.
        exit(0)
    }

    static func handleNotification(input: ClaudeHookInput, pid: Int32, tty: String?, client: BridgeClient) {
        let type = input.notificationType ?? ""
        switch type {
        case "permission_prompt", "agent_needs_input", "elicitation_dialog":
            var event = makeEvent(.approvalRequest, input: input, pid: pid, tty: tty, summary: "Claude needs your attention")
            event.toolName = input.toolName ?? "permission"
            event.preview = input.preview
            event.risk = RiskClassifier.classify(toolName: event.toolName ?? "permission", preview: event.preview ?? "")
            event.requestId = UUID().uuidString
            _ = client.send(event: event)
        case "idle_prompt", "agent_completed":
            _ = client.send(event: makeEvent(.idle, input: input, pid: pid, tty: tty, summary: "Idle"))
        default:
            _ = client.send(event: makeEvent(.running, input: input, pid: pid, tty: tty, summary: type.isEmpty ? "Notification" : type))
        }
    }

    static func makeEvent(
        _ kind: LifecycleEventKind,
        input: ClaudeHookInput,
        pid: Int32,
        tty: String?,
        summary: String,
        preview: String? = nil
    ) -> BridgeEvent {
        BridgeEvent(
            kind: kind,
            sessionId: input.sessionId,
            agentKind: .claudeCode,
            workingDirectory: input.cwd,
            gitBranch: GitBranchReader.branch(at: input.cwd),
            summary: summary,
            toolName: input.toolName,
            preview: preview ?? input.preview,
            pid: pid,
            tty: tty
        )
    }

    static func parseAgent(_ raw: String) -> AgentKind {
        switch raw.lowercased() {
        case "codex": return .codex
        case "copilot", "copilotcli", "copilot_cli": return .copilotCLI
        default: return .claudeCode
        }
    }
}
