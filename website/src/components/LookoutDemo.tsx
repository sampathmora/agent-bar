"use client";

import { useMemo, useState } from "react";
import { BinocularsIcon } from "@/components/BinocularsIcon";
import {
  AGENT_META,
  INITIAL_DEMO_SESSIONS,
  STATUS_LABEL,
  liveCount,
  runningCount,
  sortSessions,
  waitingCount,
  type AgentKind,
  type DemoSession,
  type RiskLevel,
  type SessionStatus,
} from "@/lib/demo-sessions";

type StatusFilter = "all" | SessionStatus;
type AgentFilter = "all" | AgentKind;

const RISK_STYLE: Record<RiskLevel, string> = {
  safe: "bg-white/8 text-zinc-300",
  write: "bg-amber-400/15 text-amber-300",
  shell: "bg-rose-400/15 text-rose-300",
};

export function LookoutDemo() {
  const [sessions, setSessions] = useState<DemoSession[]>(INITIAL_DEMO_SESSIONS);
  const [statusFilter, setStatusFilter] = useState<StatusFilter>("all");
  const [agentFilter, setAgentFilter] = useState<AgentFilter>("all");
  const [toast, setToast] = useState<string | null>(null);
  const [popoverOpen, setPopoverOpen] = useState(true);

  const waiting = waitingCount(sessions);
  const running = runningCount(sessions);
  const live = liveCount(sessions);
  const needsAttention = waiting > 0;

  const queue = useMemo(
    () => sortSessions(sessions.filter((session) => session.status === "waiting")),
    [sessions],
  );

  const visible = useMemo(() => {
    return sortSessions(
      sessions.filter((session) => {
        if (agentFilter !== "all" && session.agent !== agentFilter) return false;
        if (statusFilter !== "all" && session.status !== statusFilter) return false;
        return true;
      }),
    );
  }, [agentFilter, sessions, statusFilter]);

  function showToast(message: string) {
    setToast(message);
    window.setTimeout(() => setToast(null), 2200);
  }

  function resolve(id: string, decision: "allow" | "deny") {
    setSessions((current) =>
      current.map((session) => {
        if (session.id !== id) return session;
        return {
          ...session,
          status: "running",
          pending: undefined,
          summary:
            decision === "allow"
              ? "Approved from Lookout — continuing"
              : "Denied from Lookout — waiting for a revised plan",
          updatedLabel: "just now",
          updatedRank: 0,
        };
      }),
    );
  }

  function openTerminal(session: DemoSession) {
    const tty = session.tty ? ` · ${session.tty}` : "";
    showToast(`Open Terminal → ${session.terminal}${tty}`);
  }

  function resetDemo() {
    setSessions(INITIAL_DEMO_SESSIONS);
    setStatusFilter("all");
    setAgentFilter("all");
    setToast(null);
    setPopoverOpen(true);
  }

  const subtitle =
    waiting > 0
      ? `${waiting} waiting · ${running} running`
      : running > 0
        ? `${running} running`
        : "All clear";

  return (
    <div className="relative mx-auto w-full max-w-[460px]">
      <div className="overflow-hidden rounded-[28px] border border-white/10 bg-[#0c0e14] shadow-[0_40px_120px_rgba(0,0,0,0.45)]">
        <div className="flex h-8 items-center justify-between bg-black/55 px-3 text-[11px] text-zinc-300">
          <div className="flex items-center gap-3">
            <span className="font-medium">Lookout</span>
            <span className="hidden text-zinc-500 md:inline">File</span>
            <span className="hidden text-zinc-500 md:inline">Edit</span>
            <span className="hidden text-zinc-500 md:inline">View</span>
          </div>
          <div className="flex items-center gap-2.5">
            <button
              type="button"
              onClick={() => setPopoverOpen((open) => !open)}
              className="flex items-center gap-1 rounded-md px-1.5 py-0.5 hover:bg-white/10"
              aria-expanded={popoverOpen}
              aria-label="Toggle Lookout popover"
            >
              <BinocularsIcon
                className={`h-3.5 w-3.5 ${needsAttention ? "text-white" : "text-zinc-400"}`}
                filled={needsAttention}
              />
              {needsAttention ? (
                <span className="h-[7px] w-[7px] rounded-full bg-amber-400" />
              ) : null}
              {live > 0 ? (
                <span className="font-semibold tabular-nums">{live}</span>
              ) : null}
            </button>
            <span className="tabular-nums text-zinc-400">9:41</span>
          </div>
        </div>

        <div className="relative min-h-[560px] bg-[linear-gradient(180deg,#1a2233_0%,#0b1018_100%)] p-3 sm:p-4">
          {popoverOpen ? (
            <div className="ml-auto flex h-[532px] w-full max-w-[420px] flex-col overflow-hidden rounded-2xl border border-white/12 bg-[#161922]/92 shadow-2xl backdrop-blur-xl">
              <div className="flex items-center gap-2.5 px-3.5 py-3">
                <BinocularsIcon className="h-4 w-4 text-white" filled />
                <div className="min-w-0">
                  <p className="text-[15px] font-semibold leading-none">Lookout</p>
                  <p className="mt-1 text-[11px] text-zinc-400">{subtitle}</p>
                </div>
                <span className="ml-auto rounded-full bg-amber-400/15 px-1.5 py-0.5 text-[9px] font-bold tracking-wide text-amber-300">
                  DEMO
                </span>
                <button
                  type="button"
                  onClick={resetDemo}
                  className="rounded-md px-2 py-1 text-[11px] text-zinc-300 hover:bg-white/8"
                >
                  Reset Demo
                </button>
              </div>
              <div className="h-px bg-white/8" />

              {queue.length > 0 ? (
                <div className="border-b border-white/8 bg-amber-400/8 px-3 py-2.5">
                  <div className="mb-2 flex items-center gap-2">
                    <span className="text-amber-300">▲</span>
                    <p className="text-[12px] font-semibold">Needs Approval</p>
                    <span className="ml-auto text-[11px] font-semibold text-amber-300">
                      {queue.length}
                    </span>
                  </div>
                  <div className="flex max-h-[248px] flex-col gap-2 overflow-y-auto pr-0.5">
                    {queue.map((session) => (
                      <ApprovalCard
                        key={session.id}
                        session={session}
                        onApprove={() => resolve(session.id, "allow")}
                        onDeny={() => resolve(session.id, "deny")}
                        onOpenTerminal={() => openTerminal(session)}
                      />
                    ))}
                  </div>
                </div>
              ) : null}

              <div className="space-y-1.5 px-3 py-2">
                <div className="flex flex-wrap gap-1.5">
                  <FilterPill
                    label="All"
                    selected={agentFilter === "all" && statusFilter === "all"}
                    onClick={() => {
                      setAgentFilter("all");
                      setStatusFilter("all");
                    }}
                  />
                  {(["claude", "codex", "copilot"] as AgentKind[]).map((agent) => (
                    <FilterPill
                      key={agent}
                      label={AGENT_META[agent].shortName}
                      selected={agentFilter === agent}
                      onClick={() =>
                        setAgentFilter((current) => (current === agent ? "all" : agent))
                      }
                    />
                  ))}
                </div>
                <div className="flex flex-wrap gap-1.5">
                  {(["waiting", "running", "done"] as SessionStatus[]).map((status) => (
                    <FilterPill
                      key={status}
                      label={STATUS_LABEL[status]}
                      selected={statusFilter === status}
                      onClick={() =>
                        setStatusFilter((current) =>
                          current === status ? "all" : status,
                        )
                      }
                    />
                  ))}
                </div>
              </div>

              <div className="min-h-0 flex-1 overflow-y-auto px-3 pb-2">
                {visible.length === 0 ? (
                  <p className="px-2 py-10 text-center text-[12px] text-zinc-500">
                    No matching sessions
                  </p>
                ) : (
                  <div className="flex flex-col gap-2">
                    {visible.map((session, index) => (
                      <button
                        key={session.id}
                        type="button"
                        onClick={() => openTerminal(session)}
                        className="rounded-[10px] bg-white/4 px-2.5 py-2.5 text-left transition hover:bg-white/8"
                      >
                        <div className="flex items-center gap-2">
                          <span
                            className={`h-2 w-2 rounded-full ${
                              session.status === "waiting"
                                ? "bg-amber-400"
                                : session.status === "running"
                                  ? "bg-emerald-400"
                                  : "bg-zinc-500"
                            }`}
                          />
                          <span
                            className="text-[11px] font-semibold"
                            style={{ color: AGENT_META[session.agent].color }}
                          >
                            {AGENT_META[session.agent].shortName}
                          </span>
                          <span className="truncate text-[13px] font-semibold">
                            {session.projectName}
                          </span>
                          <span className="ml-auto text-[10px] font-semibold text-zinc-400">
                            {STATUS_LABEL[session.status]}
                          </span>
                          {index < 9 ? (
                            <span className="text-[10px] text-zinc-600">⌘{index + 1}</span>
                          ) : null}
                        </div>
                        <p className="mt-1 line-clamp-2 text-[12px] text-zinc-400">
                          {session.summary}
                        </p>
                        <p className="mt-1.5 truncate text-[10px] text-zinc-500">
                          {session.gitBranch} · {session.terminal}
                          {session.tty ? ` · ${session.tty}` : ""} · {session.updatedLabel}
                        </p>
                      </button>
                    ))}
                  </div>
                )}
              </div>
              <div className="border-t border-white/8 px-3.5 py-2 text-[10px] text-zinc-500">
                ⌘1–⌘9 jump to session
              </div>
            </div>
          ) : (
            <p className="pt-24 text-center text-sm text-zinc-400">
              Click the binoculars in the menu bar to open Lookout.
            </p>
          )}

          {toast ? (
            <div
              role="status"
              className="absolute bottom-5 left-1/2 z-10 -translate-x-1/2 rounded-full border border-white/10 bg-black/80 px-3 py-1.5 text-xs text-white shadow-lg"
            >
              {toast}
            </div>
          ) : null}
        </div>
      </div>
      <p className="mt-3 text-center text-xs text-zinc-500">
        Interactive sample inspired by Lookout Demo Mode. Approve, deny, filter, and jump
        actions stay in this page.
      </p>
    </div>
  );
}

function FilterPill({
  label,
  selected,
  onClick,
}: {
  label: string;
  selected: boolean;
  onClick: () => void;
}) {
  return (
    <button
      type="button"
      onClick={onClick}
      className={`rounded-full px-2.5 py-1 text-[11px] ${
        selected
          ? "bg-white/14 font-semibold text-white"
          : "bg-white/5 font-medium text-zinc-400 hover:bg-white/8"
      }`}
    >
      {label}
    </button>
  );
}

function ApprovalCard({
  session,
  onApprove,
  onDeny,
  onOpenTerminal,
}: {
  session: DemoSession;
  onApprove: () => void;
  onDeny: () => void;
  onOpenTerminal: () => void;
}) {
  const approval = session.pending;
  if (!approval) return null;

  return (
    <div className="rounded-[10px] border border-white/8 bg-white/5 p-2">
      <div className="flex items-center gap-2">
        <span
          className="text-[11px] font-semibold"
          style={{ color: AGENT_META[session.agent].color }}
        >
          {AGENT_META[session.agent].shortName}
        </span>
        <span className="text-[12px] font-medium">{session.projectName}</span>
        <span className="truncate font-mono text-[10px] text-zinc-500">
          {session.gitBranch}
        </span>
        <span
          className={`ml-auto rounded-full px-1.5 py-0.5 text-[9px] font-bold uppercase ${RISK_STYLE[approval.risk]}`}
        >
          {approval.risk}
        </span>
      </div>
      <p className="mt-1.5 text-[11px] font-semibold text-zinc-400">{approval.toolName}</p>
      <p className="mt-1 rounded-md bg-black/30 px-1.5 py-1 font-mono text-[11px] text-zinc-200">
        {approval.preview}
      </p>
      <div className="mt-2 flex flex-wrap items-center gap-1.5">
        <button
          type="button"
          onClick={onApprove}
          className="rounded-md bg-emerald-500 px-2 py-1 text-[11px] font-semibold text-emerald-950"
        >
          Approve
        </button>
        <button
          type="button"
          onClick={onDeny}
          className="rounded-md border border-white/12 px-2 py-1 text-[11px] font-medium"
        >
          Deny
        </button>
        <button
          type="button"
          onClick={onOpenTerminal}
          className="rounded-md border border-white/12 px-2 py-1 text-[11px] font-medium"
        >
          Open Terminal
        </button>
        {approval.hookAttached ? null : (
          <span className="text-[9px] text-zinc-500">Open Terminal to respond</span>
        )}
      </div>
    </div>
  );
}
