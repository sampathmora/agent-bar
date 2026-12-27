import Foundation

public enum LifecycleEventKind: String, Codable, Sendable, Hashable {
    case sessionStart = "session_start"
    case running
    case approvalRequest = "approval_request"
    case approvalResponse = "approval_response"
    case sessionDone = "session_done"
    case idle
    case error
}

public struct BridgeEvent: Codable, Equatable, Sendable {
    public var kind: LifecycleEventKind
    public var sessionId: String
    public var agentKind: AgentKind
    public var workingDirectory: String?
    public var gitBranch: String?
    public var summary: String?
    public var toolName: String?
    public var preview: String?
    public var risk: RiskLevel?
    public var requestId: String?
    public var decision: ApprovalDecision?
    public var pid: Int32?
    public var tty: String?
    public var timestamp: Date

    public init(
        kind: LifecycleEventKind,
        sessionId: String,
        agentKind: AgentKind,
        workingDirectory: String? = nil,
        gitBranch: String? = nil,
        summary: String? = nil,
        toolName: String? = nil,
        preview: String? = nil,
        risk: RiskLevel? = nil,
        requestId: String? = nil,
        decision: ApprovalDecision? = nil,
        pid: Int32? = nil,
        tty: String? = nil,
        timestamp: Date = Date()
    ) {
        self.kind = kind
        self.sessionId = sessionId
        self.agentKind = agentKind
        self.workingDirectory = workingDirectory
        self.gitBranch = gitBranch
        self.summary = summary
        self.toolName = toolName
        self.preview = preview
        self.risk = risk
        self.requestId = requestId
        self.decision = decision
        self.pid = pid
        self.tty = tty
        self.timestamp = timestamp
    }
}

public enum BridgeMessageType: String, Codable, Sendable {
    case event
    case waitApproval = "wait_approval"
    case approvalResponse = "approval_response"
    case ping
    case pong
    case ack
    case error
}

public struct BridgeMessage: Codable, Equatable, Sendable {
    public var type: BridgeMessageType
    public var event: BridgeEvent?
    public var requestId: String?
    public var decision: ApprovalDecision?
    public var message: String?

    public init(
        type: BridgeMessageType,
        event: BridgeEvent? = nil,
        requestId: String? = nil,
        decision: ApprovalDecision? = nil,
        message: String? = nil
    ) {
        self.type = type
        self.event = event
        self.requestId = requestId
        self.decision = decision
        self.message = message
    }
}

public enum BridgeProtocol {
    public static let encoder: JSONEncoder = {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.sortedKeys]
        return encoder
    }()

    public static let decoder: JSONDecoder = {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }()

    public static func encode(_ message: BridgeMessage) throws -> Data {
        var data = try encoder.encode(message)
        data.append(0x0A)
        return data
    }

    public static func decode(_ data: Data) throws -> BridgeMessage {
        let trimmed: Data
        if let last = data.last, last == 0x0A {
            trimmed = data.dropLast()
        } else {
            trimmed = data
        }
        return try decoder.decode(BridgeMessage.self, from: trimmed)
    }

    public static func encodeEvent(_ event: BridgeEvent) throws -> Data {
        try encode(BridgeMessage(type: .event, event: event))
    }

    public static func decodeEventLine(_ line: String) throws -> BridgeEvent {
        guard let data = line.data(using: .utf8) else {
            throw BridgeProtocolError.invalidUTF8
        }
        if let message = try? decoder.decode(BridgeMessage.self, from: data), let event = message.event {
            return event
        }
        return try decoder.decode(BridgeEvent.self, from: data)
    }
}

public enum BridgeProtocolError: Error, Equatable {
    case invalidUTF8
    case incomplete
}

public struct ClaudeHookInput: Equatable, Sendable {
    public var sessionId: String
    public var hookEventName: String
    public var cwd: String
    public var toolName: String?
    public var toolInput: [String: String]
    public var notificationType: String?
    public var transcriptPath: String?
    public var permissionMode: String?

    public init(
        sessionId: String,
        hookEventName: String,
        cwd: String,
        toolName: String? = nil,
        toolInput: [String: String] = [:],
        notificationType: String? = nil,
        transcriptPath: String? = nil,
        permissionMode: String? = nil
    ) {
        self.sessionId = sessionId
        self.hookEventName = hookEventName
        self.cwd = cwd
        self.toolName = toolName
        self.toolInput = toolInput
        self.notificationType = notificationType
        self.transcriptPath = transcriptPath
        self.permissionMode = permissionMode
    }

    public static func parse(_ data: Data) -> ClaudeHookInput? {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }
        let sessionId = (object["session_id"] as? String) ?? UUID().uuidString
        let event = (object["hook_event_name"] as? String) ?? ""
        let cwd = (object["cwd"] as? String) ?? FileManager.default.currentDirectoryPath
        let toolName = object["tool_name"] as? String
        var toolInput: [String: String] = [:]
        if let raw = object["tool_input"] as? [String: Any] {
            for (key, value) in raw {
                if let string = value as? String {
                    toolInput[key] = string
                } else if JSONSerialization.isValidJSONObject(value),
                          let encoded = try? JSONSerialization.data(withJSONObject: value),
                          let string = String(data: encoded, encoding: .utf8) {
                    toolInput[key] = string
                } else {
                    toolInput[key] = String(describing: value)
                }
            }
        }
        return ClaudeHookInput(
            sessionId: sessionId,
            hookEventName: event,
            cwd: cwd,
            toolName: toolName,
            toolInput: toolInput,
            notificationType: object["notification_type"] as? String ?? object["type"] as? String,
            transcriptPath: object["transcript_path"] as? String,
            permissionMode: object["permission_mode"] as? String
        )
    }

    public var preview: String {
        var anyInput: [String: Any] = [:]
        for (key, value) in toolInput { anyInput[key] = value }
        return RiskClassifier.preview(toolName: toolName ?? "tool", input: anyInput)
    }
}

public enum ClaudeHookDecision {
    public static func permissionRequestJSON(allow: Bool, message: String? = nil) -> String {
        if allow {
            return """
            {"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"allow"}}}
            """
        }
        let reason = message ?? "Denied from Lookout"
        let escaped = reason.replacingOccurrences(of: "\\", with: "\\\\").replacingOccurrences(of: "\"", with: "\\\"")
        return """
        {"hookSpecificOutput":{"hookEventName":"PermissionRequest","decision":{"behavior":"deny","message":"\(escaped)"}}}
        """
    }
}
