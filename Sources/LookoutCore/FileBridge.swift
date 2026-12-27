import Foundation

public enum FileBridge {
    public static func writeEvent(_ event: BridgeEvent) throws {
        try AppPaths.ensureSupportDirectories()
        let name = "\(Int(event.timestamp.timeIntervalSince1970 * 1000))-\(event.sessionId)-\(event.kind.rawValue).json"
        let url = AppPaths.eventsDirectory.appendingPathComponent(name)
        let data = try BridgeProtocol.encoder.encode(event)
        try data.write(to: url, options: .atomic)
    }

    public static func drainEvents() -> [BridgeEvent] {
        let fm = FileManager.default
        guard let files = try? fm.contentsOfDirectory(at: AppPaths.eventsDirectory, includingPropertiesForKeys: nil) else {
            return []
        }
        var events: [BridgeEvent] = []
        for url in files.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
            guard url.pathExtension == "json", let data = try? Data(contentsOf: url) else { continue }
            if let event = try? BridgeProtocol.decoder.decode(BridgeEvent.self, from: data) {
                events.append(event)
            }
            try? fm.removeItem(at: url)
        }
        return events
    }

    public static func writePending(requestId: String, event: BridgeEvent) throws {
        try AppPaths.ensureSupportDirectories()
        let url = AppPaths.pendingDirectory.appendingPathComponent("\(requestId).json")
        try BridgeProtocol.encoder.encode(event).write(to: url, options: .atomic)
    }

    public static func writeDecision(requestId: String, decision: ApprovalDecision) throws {
        try AppPaths.ensureSupportDirectories()
        let url = AppPaths.decisionsDirectory.appendingPathComponent("\(requestId).json")
        let payload = ["decision": decision.rawValue, "requestId": requestId]
        let data = try JSONSerialization.data(withJSONObject: payload, options: [.sortedKeys])
        try data.write(to: url, options: .atomic)
        try? FileManager.default.removeItem(at: AppPaths.pendingDirectory.appendingPathComponent("\(requestId).json"))
    }

    public static func pollDecision(requestId: String, timeout: TimeInterval, interval: TimeInterval = 0.2) -> ApprovalDecision? {
        let url = AppPaths.decisionsDirectory.appendingPathComponent("\(requestId).json")
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if let data = try? Data(contentsOf: url),
               let object = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
               let raw = object["decision"] as? String,
               let decision = ApprovalDecision(rawValue: raw) {
                try? FileManager.default.removeItem(at: url)
                return decision
            }
            Thread.sleep(forTimeInterval: interval)
        }
        return nil
    }

    public static func pendingApprovals() -> [BridgeEvent] {
        let fm = FileManager.default
        guard let files = try? fm.contentsOfDirectory(at: AppPaths.pendingDirectory, includingPropertiesForKeys: nil) else {
            return []
        }
        return files.compactMap { url in
            guard url.pathExtension == "json", let data = try? Data(contentsOf: url) else { return nil }
            return try? BridgeProtocol.decoder.decode(BridgeEvent.self, from: data)
        }
    }
}
