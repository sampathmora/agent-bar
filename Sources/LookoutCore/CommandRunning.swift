import Foundation
import Darwin

public protocol CommandRunning: Sendable {
    func run(_ launchPath: String, arguments: [String], timeout: TimeInterval) -> CommandResult
}

public struct CommandResult: Equatable, Sendable {
    public var exitCode: Int32
    public var stdout: String
    public var stderr: String

    public init(exitCode: Int32, stdout: String, stderr: String) {
        self.exitCode = exitCode
        self.stdout = stdout
        self.stderr = stderr
    }

    public var succeeded: Bool { exitCode == 0 }
}

public struct SystemCommandRunner: CommandRunning {
    public init() {}

    public func run(_ launchPath: String, arguments: [String], timeout: TimeInterval = 2.0) -> CommandResult {
        let process = Process()
        process.executableURL = URL(fileURLWithPath: launchPath)
        process.arguments = arguments
        let stdout = Pipe()
        let stderr = Pipe()
        process.standardOutput = stdout
        process.standardError = stderr
        process.standardInput = FileHandle.nullDevice

        do {
            try process.run()
        } catch {
            return CommandResult(exitCode: 127, stdout: "", stderr: error.localizedDescription)
        }

        let group = DispatchGroup()
        group.enter()
        DispatchQueue.global(qos: .utility).async {
            process.waitUntilExit()
            group.leave()
        }
        let waited = group.wait(timeout: .now() + timeout)
        if waited == .timedOut {
            process.terminate()
            return CommandResult(exitCode: 124, stdout: "", stderr: "timed out")
        }

        let outData = stdout.fileHandleForReading.readDataToEndOfFile()
        let errData = stderr.fileHandleForReading.readDataToEndOfFile()
        return CommandResult(
            exitCode: process.terminationStatus,
            stdout: String(data: outData, encoding: .utf8) ?? "",
            stderr: String(data: errData, encoding: .utf8) ?? ""
        )
    }
}

public enum GitBranchReader {
    public static func branch(at directory: String, runner: CommandRunning = SystemCommandRunner()) -> String? {
        guard !directory.isEmpty else { return nil }
        let result = runner.run("/usr/bin/git", arguments: ["-C", directory, "rev-parse", "--abbrev-ref", "HEAD"], timeout: 1.0)
        guard result.succeeded else { return nil }
        let branch = result.stdout.trimmingCharacters(in: .whitespacesAndNewlines)
        if branch.isEmpty || branch == "HEAD" { return branch.isEmpty ? nil : "HEAD" }
        return branch
    }
}

public enum ProcessLiveness {
    public static func isAlive(_ pid: Int32) -> Bool {
        if pid <= 0 { return false }
        return kill(pid, 0) == 0
    }
}
