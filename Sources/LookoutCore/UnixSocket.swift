import Foundation
import Darwin

enum UnixSocketError: Error {
    case createFailed
    case bindFailed
    case listenFailed
    case connectFailed
    case pathTooLong
    case writeFailed
    case readFailed
}

final class UnixSocket: @unchecked Sendable {
    private(set) var fd: Int32

    init(fd: Int32) {
        self.fd = fd
    }

    deinit {
        close()
    }

    func close() {
        if fd >= 0 {
            Darwin.close(fd)
            fd = -1
        }
    }

    static func makeAddress(path: String) throws -> sockaddr_un {
        var addr = sockaddr_un()
        addr.sun_family = sa_family_t(AF_UNIX)
        let utf8 = Array(path.utf8)
        let maxLen = MemoryLayout.size(ofValue: addr.sun_path)
        guard utf8.count < maxLen else { throw UnixSocketError.pathTooLong }
        withUnsafeMutableBytes(of: &addr.sun_path) { buffer in
            for (index, byte) in utf8.enumerated() {
                buffer[index] = byte
            }
            buffer[utf8.count] = 0
        }
        return addr
    }

    static func listen(path: String) throws -> UnixSocket {
        unlink(path)
        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else { throw UnixSocketError.createFailed }
        var addr = try makeAddress(path: path)
        let size = socklen_t(MemoryLayout<sockaddr_un>.size)
        let bindResult = withUnsafePointer(to: &addr) { pointer in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockaddrPointer in
                Darwin.bind(fd, sockaddrPointer, size)
            }
        }
        guard bindResult == 0 else {
            Darwin.close(fd)
            throw UnixSocketError.bindFailed
        }
        chmod(path, 0o600)
        guard Darwin.listen(fd, 16) == 0 else {
            Darwin.close(fd)
            throw UnixSocketError.listenFailed
        }
        return UnixSocket(fd: fd)
    }

    static func connect(path: String, timeout: TimeInterval = 1.5) throws -> UnixSocket {
        let fd = socket(AF_UNIX, SOCK_STREAM, 0)
        guard fd >= 0 else { throw UnixSocketError.createFailed }
        var timeoutVal = timeval(tv_sec: Int(timeout), tv_usec: 0)
        setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &timeoutVal, socklen_t(MemoryLayout<timeval>.size))
        setsockopt(fd, SOL_SOCKET, SO_SNDTIMEO, &timeoutVal, socklen_t(MemoryLayout<timeval>.size))
        var addr = try makeAddress(path: path)
        let size = socklen_t(MemoryLayout<sockaddr_un>.size)
        let result = withUnsafePointer(to: &addr) { pointer in
            pointer.withMemoryRebound(to: sockaddr.self, capacity: 1) { sockaddrPointer in
                Darwin.connect(fd, sockaddrPointer, size)
            }
        }
        guard result == 0 else {
            Darwin.close(fd)
            throw UnixSocketError.connectFailed
        }
        return UnixSocket(fd: fd)
    }

    func accept() -> UnixSocket? {
        let client = Darwin.accept(fd, nil, nil)
        guard client >= 0 else { return nil }
        return UnixSocket(fd: client)
    }

    func writeAll(_ data: Data) throws {
        try data.withUnsafeBytes { buffer in
            guard let base = buffer.baseAddress else { return }
            var sent = 0
            while sent < data.count {
                let n = Darwin.write(fd, base.advanced(by: sent), data.count - sent)
                if n <= 0 { throw UnixSocketError.writeFailed }
                sent += n
            }
        }
    }

    func readLine(maxBytes: Int = 1_048_576) throws -> Data {
        var collected = Data()
        var byte: UInt8 = 0
        while collected.count < maxBytes {
            let n = Darwin.read(fd, &byte, 1)
            if n == 0 { break }
            if n < 0 { throw UnixSocketError.readFailed }
            collected.append(byte)
            if byte == 0x0A { break }
        }
        return collected
    }

    func setReadTimeout(_ timeout: TimeInterval) {
        var timeoutVal = timeval(tv_sec: Int(timeout), tv_usec: Int32((timeout.truncatingRemainder(dividingBy: 1)) * 1_000_000))
        setsockopt(fd, SOL_SOCKET, SO_RCVTIMEO, &timeoutVal, socklen_t(MemoryLayout<timeval>.size))
    }
}
