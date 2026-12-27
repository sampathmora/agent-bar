export type AgentKind = "claude" | "codex" | "copilot";
export type SessionStatus = "waiting" | "running" | "done";
export type RiskLevel = "safe" | "write" | "shell";

export type PendingApproval = {
  toolName: string;
  preview: string;
  risk: RiskLevel;
  hookAttached: boolean;
};

export type DemoSession = {
  id: string;
  agent: AgentKind;
  status: SessionStatus;
  projectName: string;
  gitBranch: string;
  summary: string;
  workingDirectory: string;
  terminal: string;
  tty?: string;
  updatedLabel: string;
  updatedRank: number;
  pending?: PendingApproval;
};

export const AGENT_META: Record<
  AgentKind,
  { shortName: string; displayName: string; color: string }
> = {
  claude: { shortName: "Claude", displayName: "Claude Code", color: "var(--claude)" },
  codex: { shortName: "Codex", displayName: "Codex", color: "var(--codex)" },
  copilot: {
    shortName: "Copilot",
    displayName: "GitHub Copilot CLI",
    color: "var(--copilot)",
  },
};

export const STATUS_LABEL: Record<SessionStatus, string> = {
  waiting: "Waiting",
  running: "Running",
  done: "Done",
};

export const STATUS_RANK: Record<SessionStatus, number> = {
  waiting: 0,
  running: 1,
  done: 2,
};

/** Sample sessions modeled on Lookout Demo Mode, plus a Safe read so every risk badge is visible. */
export const INITIAL_DEMO_SESSIONS: DemoSession[] = [
  {
    id: "demo-claude-approval",
    agent: "claude",
    status: "waiting",
    projectName: "lookout",
    gitBranch: "cursor/approval-queue",
    summary: "Waiting for approval: Bash",
    workingDirectory: "/Users/sampath/Projects/lookout",
    terminal: "iTerm2",
    tty: "ttys003",
    updatedLabel: "42s ago",
    updatedRank: 42,
    pending: {
      toolName: "Bash",
      preview: "swift test --filter ApprovalBridge",
      risk: "shell",
      hookAttached: true,
    },
  },
  {
    id: "demo-copilot-approval",
    agent: "copilot",
    status: "waiting",
    projectName: "docs-site",
    gitBranch: "main",
    summary: "Waiting for approval: shell",
    workingDirectory: "/Users/sampath/Projects/docs-site",
    terminal: "Terminal",
    tty: "ttys008",
    updatedLabel: "11s ago",
    updatedRank: 11,
    pending: {
      toolName: "shell",
      preview: "rm -rf dist && npm run build",
      risk: "shell",
      hookAttached: false,
    },
  },
  {
    id: "demo-codex-write",
    agent: "codex",
    status: "waiting",
    projectName: "mobile-app",
    gitBranch: "ui/settings",
    summary: "Waiting for approval: apply_patch",
    workingDirectory: "/Users/sampath/Projects/mobile-app",
    terminal: "Cursor",
    tty: "ttys014",
    updatedLabel: "19s ago",
    updatedRank: 19,
    pending: {
      toolName: "apply_patch",
      preview: "Sources/Settings/NotificationPreferences.swift",
      risk: "write",
      hookAttached: true,
    },
  },
  {
    id: "demo-claude-safe",
    agent: "claude",
    status: "waiting",
    projectName: "lookout",
    gitBranch: "main",
    summary: "Waiting for approval: Read",
    workingDirectory: "/Users/sampath/Projects/lookout",
    terminal: "Ghostty",
    tty: "ttys006",
    updatedLabel: "8s ago",
    updatedRank: 8,
    pending: {
      toolName: "Read",
      preview: "Package.swift",
      risk: "safe",
      hookAttached: true,
    },
  },
  {
    id: "demo-codex-running",
    agent: "codex",
    status: "running",
    projectName: "api-gateway",
    gitBranch: "feat/auth-middleware",
    summary: "Refactoring auth middleware and adding request tracing",
    workingDirectory: "/Users/sampath/Projects/api-gateway",
    terminal: "Ghostty",
    tty: "ttys005",
    updatedLabel: "8s ago",
    updatedRank: 8,
  },
  {
    id: "demo-claude-running",
    agent: "claude",
    status: "running",
    projectName: "billing-service",
    gitBranch: "invoice-export",
    summary: "Editing Sources/Billing/InvoiceExporter.swift",
    workingDirectory: "/Users/sampath/Projects/billing-service",
    terminal: "Warp",
    tty: "ttys011",
    updatedLabel: "3s ago",
    updatedRank: 3,
  },
  {
    id: "demo-claude-done",
    agent: "claude",
    status: "done",
    projectName: "lookout",
    gitBranch: "main",
    summary: "Added hook installer backup flow",
    workingDirectory: "/Users/sampath/Projects/lookout",
    terminal: "iTerm2",
    tty: "ttys002",
    updatedLabel: "4m ago",
    updatedRank: 240,
  },
  {
    id: "demo-copilot-done",
    agent: "copilot",
    status: "done",
    projectName: "design-system",
    gitBranch: "tokens",
    summary: "Documented spacing tokens in README",
    workingDirectory: "/Users/sampath/Projects/design-system",
    terminal: "VS Code",
    updatedLabel: "12m ago",
    updatedRank: 720,
  },
];

export function sortSessions(sessions: DemoSession[]): DemoSession[] {
  return [...sessions].sort((lhs, rhs) => {
    if (STATUS_RANK[lhs.status] !== STATUS_RANK[rhs.status]) {
      return STATUS_RANK[lhs.status] - STATUS_RANK[rhs.status];
    }
    if (lhs.updatedRank !== rhs.updatedRank) {
      return lhs.updatedRank - rhs.updatedRank;
    }
    return lhs.projectName.localeCompare(rhs.projectName);
  });
}

export function liveCount(sessions: DemoSession[]): number {
  return sessions.filter(
    (session) => session.status === "running" || session.status === "waiting",
  ).length;
}

export function waitingCount(sessions: DemoSession[]): number {
  return sessions.filter((session) => session.status === "waiting").length;
}

export function runningCount(sessions: DemoSession[]): number {
  return sessions.filter((session) => session.status === "running").length;
}
