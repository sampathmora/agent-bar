import Foundation

public enum DemoSessions {
    public static func samples(now: Date = Date()) -> [AgentSession] {
        [
            AgentSession(
                id: "demo-claude-approval",
                agentKind: .claudeCode,
                status: .waitingForApproval,
                projectName: "lookout",
                workingDirectory: "/Users/sampath/Projects/lookout",
                gitBranch: "cursor/approval-queue",
                summary: "Waiting for approval: Bash",
                pendingApproval: PendingApproval(
                    id: "demo-approval-claude",
                    toolName: "Bash",
                    preview: "swift test --filter ApprovalBridge",
                    risk: .shell,
                    requestedAt: now.addingTimeInterval(-42),
                    hookAttached: true
                ),
                terminalInfo: TerminalInfo(app: .iTerm2, tty: "/dev/ttys003", pid: 4242, tabHint: "ttys003"),
                startedAt: now.addingTimeInterval(-18 * 60),
                updatedAt: now.addingTimeInterval(-42),
                pid: 4242,
                source: .demo
            ),
            AgentSession(
                id: "demo-copilot-approval",
                agentKind: .copilotCLI,
                status: .waitingForApproval,
                projectName: "docs-site",
                workingDirectory: "/Users/sampath/Projects/docs-site",
                gitBranch: "main",
                summary: "Waiting for approval: shell",
                pendingApproval: PendingApproval(
                    id: "demo-approval-copilot",
                    toolName: "shell",
                    preview: "rm -rf dist && npm run build",
                    risk: .shell,
                    requestedAt: now.addingTimeInterval(-11),
                    hookAttached: false
                ),
                terminalInfo: TerminalInfo(app: .terminal, tty: "/dev/ttys008", pid: 4301, tabHint: "ttys008"),
                startedAt: now.addingTimeInterval(-9 * 60),
                updatedAt: now.addingTimeInterval(-11),
                pid: 4301,
                source: .demo
            ),
            AgentSession(
                id: "demo-codex-running",
                agentKind: .codex,
                status: .running,
                projectName: "api-gateway",
                workingDirectory: "/Users/sampath/Projects/api-gateway",
                gitBranch: "feat/auth-middleware",
                summary: "Refactoring auth middleware and adding request tracing",
                terminalInfo: TerminalInfo(app: .ghostty, tty: "/dev/ttys005", pid: 4410, tabHint: "ttys005"),
                startedAt: now.addingTimeInterval(-26 * 60),
                updatedAt: now.addingTimeInterval(-8),
                pid: 4410,
                source: .demo
            ),
            AgentSession(
                id: "demo-claude-running",
                agentKind: .claudeCode,
                status: .running,
                projectName: "billing-service",
                workingDirectory: "/Users/sampath/Projects/billing-service",
                gitBranch: "invoice-export",
                summary: "Editing Sources/Billing/InvoiceExporter.swift",
                pendingApproval: nil,
                terminalInfo: TerminalInfo(app: .warp, tty: "/dev/ttys011", pid: 4502, tabHint: "ttys011"),
                startedAt: now.addingTimeInterval(-7 * 60),
                updatedAt: now.addingTimeInterval(-3),
                pid: 4502,
                source: .demo
            ),
            AgentSession(
                id: "demo-codex-write",
                agentKind: .codex,
                status: .waitingForApproval,
                projectName: "mobile-app",
                workingDirectory: "/Users/sampath/Projects/mobile-app",
                gitBranch: "ui/settings",
                summary: "Waiting for approval: apply_patch",
                pendingApproval: PendingApproval(
                    id: "demo-approval-codex",
                    toolName: "apply_patch",
                    preview: "Sources/Settings/NotificationPreferences.swift",
                    risk: .write,
                    requestedAt: now.addingTimeInterval(-19),
                    hookAttached: true
                ),
                terminalInfo: TerminalInfo(app: .cursor, tty: "/dev/ttys014", pid: 4608, tabHint: "ttys014"),
                startedAt: now.addingTimeInterval(-14 * 60),
                updatedAt: now.addingTimeInterval(-19),
                pid: 4608,
                source: .demo
            ),
            AgentSession(
                id: "demo-claude-done",
                agentKind: .claudeCode,
                status: .done,
                projectName: "lookout",
                workingDirectory: "/Users/sampath/Projects/lookout",
                gitBranch: "main",
                summary: "Added hook installer backup flow",
                terminalInfo: TerminalInfo(app: .iTerm2, tty: "/dev/ttys002", pid: 3900),
                startedAt: now.addingTimeInterval(-52 * 60),
                updatedAt: now.addingTimeInterval(-4 * 60),
                pid: 3900,
                source: .demo
            ),
            AgentSession(
                id: "demo-copilot-done",
                agentKind: .copilotCLI,
                status: .done,
                projectName: "design-system",
                workingDirectory: "/Users/sampath/Projects/design-system",
                gitBranch: "tokens",
                summary: "Documented spacing tokens in README",
                terminalInfo: TerminalInfo(app: .vscode, pid: 4012),
                startedAt: now.addingTimeInterval(-70 * 60),
                updatedAt: now.addingTimeInterval(-12 * 60),
                pid: 4012,
                source: .demo
            )
        ]
    }
}

public struct DemoProvider: AgentProvider {
    public let kind: AgentKind = .claudeCode
    public init() {}

    public func discoverSessions() async -> [AgentSession] {
        DemoSessions.samples()
    }
}
