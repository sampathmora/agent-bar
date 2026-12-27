import Foundation
import Darwin

public final class BridgeServer: @unchecked Sendable {
    public var onEvent: ((BridgeEvent) -> Void)?

    private let socketPath: String
    private var listenSocket: UnixSocket?
    private var running = false
    private let queue = DispatchQueue(label: "app.lookout.bridge-server")
    private let waitersLock = NSLock()
    private var waiters: [String: UnixSocket] = [:]

    public init(socketPath: String = AppPaths.socketURL.path) {
        self.socketPath = socketPath
    }

    public var isRunning: Bool { running }

    public func start() throws {
        try AppPaths.ensureSupportDirectories()
        let socket = try UnixSocket.listen(path: socketPath)
        listenSocket = socket
        running = true
        queue.async { [weak self] in
            self?.acceptLoop()
        }
    }

    public func stop() {
        running = false
        listenSocket?.close()
        listenSocket = nil
        unlink(socketPath)
        waitersLock.lock()
        for (_, socket) in waiters {
            socket.close()
        }
        waiters.removeAll()
        waitersLock.unlock()
    }

    public func respond(requestId: String, decision: ApprovalDecision) {
        waitersLock.lock()
        let waiter = waiters.removeValue(forKey: requestId)
        waitersLock.unlock()

        let message = BridgeMessage(type: .approvalResponse, requestId: requestId, decision: decision)
        if let waiter, let data = try? BridgeProtocol.encode(message) {
            try? waiter.writeAll(data)
            waiter.close()
        }
        try? FileBridge.writeDecision(requestId: requestId, decision: decision)
    }

    private func acceptLoop() {
        while running, let server = listenSocket {
            guard let client = server.accept() else {
                if running { Thread.sleep(forTimeInterval: 0.05) }
                continue
            }
            DispatchQueue.global(qos: .userInitiated).async { [weak self] in
                self?.handle(client: client)
            }
        }
    }

    private func handle(client: UnixSocket) {
        defer {
            waitersLock.lock()
            let held = waiters.values.contains { $0 === client }
            waitersLock.unlock()
            if !held { client.close() }
        }

        guard let line = try? client.readLine(), !line.isEmpty else { return }
        guard let message = try? BridgeProtocol.decode(line) else { return }

        switch message.type {
        case .ping:
            if let data = try? BridgeProtocol.encode(BridgeMessage(type: .pong)) {
                try? client.writeAll(data)
            }
        case .event:
            if let event = message.event {
                onEvent?(event)
                if event.kind == .approvalRequest, let requestId = event.requestId {
                    try? FileBridge.writePending(requestId: requestId, event: event)
                }
            }
            if let data = try? BridgeProtocol.encode(BridgeMessage(type: .ack)) {
                try? client.writeAll(data)
            }
        case .waitApproval:
            guard let requestId = message.requestId else { return }
            waitersLock.lock()
            waiters[requestId] = client
            waitersLock.unlock()
            client.setReadTimeout(TimeInterval(HookConfigMerger.permissionTimeoutSeconds))
            // Keep the connection open until respond() writes a decision.
            // A dummy read waits until the peer closes or we write.
            _ = try? client.readLine()
        default:
            break
        }
    }
}

public struct BridgeClient: Sendable {
    public var socketPath: String

    public init(socketPath: String = AppPaths.socketURL.path) {
        self.socketPath = socketPath
    }

    public func ping() -> Bool {
        guard let socket = try? UnixSocket.connect(path: socketPath) else { return false }
        defer { socket.close() }
        guard let data = try? BridgeProtocol.encode(BridgeMessage(type: .ping)) else { return false }
        do {
            try socket.writeAll(data)
            let line = try socket.readLine()
            let message = try BridgeProtocol.decode(line)
            return message.type == .pong
        } catch {
            return false
        }
    }

    public func send(event: BridgeEvent) -> Bool {
        if let socket = try? UnixSocket.connect(path: socketPath) {
            defer { socket.close() }
            do {
                try socket.writeAll(try BridgeProtocol.encodeEvent(event))
                _ = try? socket.readLine()
                return true
            } catch {
                // Fall through to file bridge.
            }
        }
        do {
            try FileBridge.writeEvent(event)
            if event.kind == .approvalRequest, let requestId = event.requestId {
                try FileBridge.writePending(requestId: requestId, event: event)
            }
            return true
        } catch {
            return false
        }
    }

    public func waitForApproval(requestId: String, timeout: TimeInterval) -> ApprovalDecision? {
        if let socket = try? UnixSocket.connect(path: socketPath, timeout: timeout) {
            socket.setReadTimeout(timeout)
            do {
                try socket.writeAll(try BridgeProtocol.encode(BridgeMessage(type: .waitApproval, requestId: requestId)))
                let line = try socket.readLine()
                socket.close()
                if let message = try? BridgeProtocol.decode(line), message.decision != nil {
                    return message.decision
                }
            } catch {
                socket.close()
            }
        }
        return FileBridge.pollDecision(requestId: requestId, timeout: timeout)
    }
}
