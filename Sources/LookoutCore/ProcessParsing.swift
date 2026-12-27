import Foundation

public struct ProcessRecord: Equatable, Sendable, Hashable {
    public var pid: Int32
    public var ppid: Int32
    public var tty: String?
    public var comm: String
    public var args: String

    public init(pid: Int32, ppid: Int32, tty: String?, comm: String, args: String) {
        self.pid = pid
        self.ppid = ppid
        self.tty = tty
        self.comm = comm
        self.args = args
    }

    public var executableName: String {
        let raw = comm.split(separator: "/").last.map(String.init) ?? comm
        return raw.lowercased()
    }
}

public enum ProcessTableParser {
    /// Parses `ps -axo pid=,ppid=,tty=,comm=,args=` output.
    public static func parse(_ output: String) -> [ProcessRecord] {
        output.split(whereSeparator: \.isNewline).compactMap { line in
            parseLine(String(line))
        }
    }

    public static func parseLine(_ line: String) -> ProcessRecord? {
        let trimmed = line.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return nil }

        let parts = trimmed.split(maxSplits: 4, omittingEmptySubsequences: true, whereSeparator: { $0.isWhitespace })
        guard parts.count >= 4,
              let pid = Int32(parts[0]),
              let ppid = Int32(parts[1]) else {
            return nil
        }
        let ttyRaw = String(parts[2])
        let tty = (ttyRaw == "??" || ttyRaw == "-" || ttyRaw == "?") ? nil : normalizeTTY(ttyRaw)
        let comm = String(parts[3])
        let args = parts.count >= 5 ? String(parts[4]).trimmingCharacters(in: .whitespaces) : comm
        return ProcessRecord(pid: pid, ppid: ppid, tty: tty, comm: comm, args: args)
    }

    public static func normalizeTTY(_ tty: String) -> String {
        if tty.hasPrefix("/dev/") { return tty }
        if tty.hasPrefix("tty") { return "/dev/\(tty)" }
        return "/dev/\(tty)"
    }

    public static func index(byPID records: [ProcessRecord]) -> [Int32: ProcessRecord] {
        Dictionary(uniqueKeysWithValues: records.map { ($0.pid, $0) })
    }

    public static func ancestors(of pid: Int32, in table: [Int32: ProcessRecord], limit: Int = 24) -> [ProcessRecord] {
        var result: [ProcessRecord] = []
        var current = pid
        var seen: Set<Int32> = []
        while result.count < limit, let record = table[current], !seen.contains(current) {
            result.append(record)
            seen.insert(current)
            if record.ppid <= 1 || record.ppid == current { break }
            current = record.ppid
        }
        return result
    }
}

public enum AgentProcessMatcher {
    public static func kind(for record: ProcessRecord) -> AgentKind? {
        let name = record.executableName
        let args = record.args.lowercased()

        if isClaude(name: name, args: args) { return .claudeCode }
        if isCodex(name: name, args: args) { return .codex }
        if isCopilot(name: name, args: args) { return .copilotCLI }
        return nil
    }

    public static func isHelperProcess(_ record: ProcessRecord) -> Bool {
        let args = record.args.lowercased()
        if args.contains("app-server") { return true }
        if args.contains("mcp-server") { return true }
        if args.contains("daemon pid-update-loop") { return true }
        if record.executableName == "agent-bridge" { return true }
        if record.args.contains("Lookout") && record.executableName.contains("lookout") { return true }
        return false
    }

    private static func isClaude(name: String, args: String) -> Bool {
        if name == "claude" { return true }
        if name.hasPrefix("claude") && !name.contains("helper") { return true }
        if args.contains("/claude ") || args.hasSuffix("/claude") { return true }
        if args.contains("@anthropic-ai/claude-code") { return true }
        return false
    }

    private static func isCodex(name: String, args: String) -> Bool {
        if args.contains("app-server") { return false }
        if name == "codex" { return true }
        if name.hasPrefix("codex-") && !name.contains("code-mode-host") { return true }
        if args.contains("@openai/codex") { return true }
        if args.contains("/codex ") || args.hasSuffix("/codex") { return true }
        return false
    }

    private static func isCopilot(name: String, args: String) -> Bool {
        if name == "copilot" { return true }
        if args.contains("@github/copilot") { return true }
        if name == "gh" && (args.contains(" copilot") || args.hasSuffix(" copilot")) { return true }
        if args.contains("/copilot ") || args.hasSuffix("/copilot") { return true }
        return false
    }
}

public enum LsofCwdParser {
    /// Parses `lsof -a -p PID -d cwd -Fn` output and returns the cwd path.
    public static func parse(_ output: String) -> String? {
        for line in output.split(whereSeparator: \.isNewline) {
            if line.hasPrefix("n") {
                let path = String(line.dropFirst())
                if path.hasPrefix("/") { return path }
            }
        }
        return nil
    }
}

public enum ClaudeRegistryParser {
    public struct Entry: Equatable, Sendable {
        public var pid: Int32
        public var sessionId: String
        public var cwd: String
        public var status: String
        public var waitingFor: String?
        public var name: String?
        public var startedAt: Date?
        public var updatedAt: Date?
        public var kind: String?
    }

    public static func parse(_ data: Data) -> Entry? {
        guard let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }
        let pidValue: Int32?
        if let pid = object["pid"] as? Int {
            pidValue = Int32(pid)
        } else if let pid = object["pid"] as? Int32 {
            pidValue = pid
        } else if let pid = object["pid"] as? String {
            pidValue = Int32(pid)
        } else {
            pidValue = nil
        }
        guard let pid = pidValue else { return nil }
        let sessionId = (object["sessionId"] as? String) ?? "claude-\(pid)"
        let cwd = (object["cwd"] as? String) ?? ""
        let status = (object["status"] as? String) ?? "busy"
        return Entry(
            pid: pid,
            sessionId: sessionId,
            cwd: cwd,
            status: status,
            waitingFor: object["waitingFor"] as? String,
            name: object["name"] as? String,
            startedAt: date(from: object["startedAt"]),
            updatedAt: date(from: object["updatedAt"]) ?? date(from: object["statusUpdatedAt"]),
            kind: object["kind"] as? String
        )
    }

    public static func sessionStatus(from registryStatus: String) -> SessionStatus {
        switch registryStatus.lowercased() {
        case "waiting": return .waitingForApproval
        case "idle": return .idle
        case "busy", "shell": return .running
        default: return .running
        }
    }

    private static func date(from value: Any?) -> Date? {
        if let ms = value as? Double {
            return Date(timeIntervalSince1970: ms > 10_000_000_000 ? ms / 1000 : ms)
        }
        if let ms = value as? Int {
            let raw = Double(ms)
            return Date(timeIntervalSince1970: raw > 10_000_000_000 ? raw / 1000 : raw)
        }
        if let string = value as? String, let ms = Double(string) {
            return Date(timeIntervalSince1970: ms > 10_000_000_000 ? ms / 1000 : ms)
        }
        return nil
    }
}

public enum CodexRolloutParser {
    public static func sessionId(fromFileName name: String) -> String? {
        // rollout-<time>-<session-id>.jsonl
        guard name.hasPrefix("rollout-"), name.hasSuffix(".jsonl") else { return nil }
        let stem = String(name.dropLast(".jsonl".count))
        let parts = stem.split(separator: "-")
        guard parts.count >= 3 else { return nil }
        // UUID is last 5 hyphen groups
        if parts.count >= 6 {
            return parts.suffix(5).joined(separator: "-")
        }
        return String(parts.last ?? "")
    }

    public static func cwd(fromJSONL line: String) -> String? {
        guard let data = line.data(using: .utf8),
              let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else {
            return nil
        }
        if let payload = object["payload"] as? [String: Any] {
            if let cwd = payload["cwd"] as? String { return cwd }
            if let cwd = payload["workdir"] as? String { return cwd }
        }
        return object["cwd"] as? String
    }
}
