import { CodeBlock } from "@/components/CodeBlock";
import { LookoutDemo } from "@/components/LookoutDemo";
import { SiteFooter } from "@/components/SiteFooter";
import { SiteHeader } from "@/components/SiteHeader";

const FEATURES = [
  {
    title: "Unified cross-agent permission queue",
    body: "Approve or deny pending tool calls for Claude Code, Codex, and GitHub Copilot CLI from one pinned queue, without hunting across terminal tabs.",
  },
  {
    title: "Hybrid detection",
    body: "A 2-second process and registry scan finds sessions immediately. When hooks are installed, agent-bridge talks over a Unix socket at lookout.sock, with a file fallback if the socket is down.",
  },
  {
    title: "Instant jump to terminal",
    body: "Click a session to focus Terminal, iTerm2, Ghostty, Warp, Cursor, VS Code, WezTerm, Alacritty, or a tmux pane.",
  },
  {
    title: "Risk classification",
    body: "Each request is tagged Safe, Write, or Shell. Destructive previews such as rm -rf, sudo, force-push, and git reset --hard escalate an otherwise safer tool to Shell.",
  },
  {
    title: "One-click Claude hook installer",
    body: "Install Hooks & Wrappers copies agent-bridge, backs up ~/.claude/settings.json, and merges Lookout hooks without removing hooks you already have.",
  },
  {
    title: "Notifications and Launch at Login",
    body: "macOS notifications can Approve, Deny, or Open Terminal. Launch at Login uses SMAppService and stays off until you opt in.",
  },
];

const HOOKS = [
  ["SessionStart", "Records a new session"],
  ["PreToolUse", "Marks the session running and captures the tool preview"],
  ["PermissionRequest", "Holds the hook until you Approve or Deny in Lookout"],
  ["PostToolUse", "Marks the session running after a tool finishes"],
  ["Notification", "Attention signal for permission prompts and idle turns"],
  ["Stop", "Marks the turn idle"],
  ["SessionEnd", "Marks the session done"],
];

const DECISIONS = [
  {
    title: "Named Lookout",
    body: "The menu bar metaphor is a lookout watching several agents at once. AgentBar felt generic; Helmsman and Conductor implied steering or launching sessions.",
  },
  {
    title: "Glanceable status item",
    body: "SF Symbol binoculars, a live count of running plus waiting sessions, and a 7pt amber dot when anything is waiting or in error. Idle drops the count and lowers opacity.",
  },
  {
    title: "Hybrid session detection",
    body: "Hooks-only would stay invisible until setup. Process scan alone is weak at waiting-for-approval. Lookout polls every two seconds and overlays bridge events when hooks exist.",
  },
  {
    title: "Local socket, not localhost HTTP",
    body: "Newline-delimited JSON over ~/Library/Application Support/Lookout/lookout.sock, with events/, pending/, and decisions/ as fallback. If Lookout is not listening, PermissionRequest exits with no decision so Claude’s own prompt remains.",
  },
  {
    title: "Three risk badges",
    body: "Read and search tools are Safe. Edit and write tools are Write. Shell tools are Shell. A destructive preview escalates. Two levels would hide the difference between editing a file and running a command.",
  },
  {
    title: "Demo Mode on first launch",
    body: "Sample Claude, Codex, and Copilot sessions load immediately so the approval queue, filters, and jump actions can be tried before any hooks are installed.",
  },
];

export default function Home() {
  return (
    <div id="top" className="flex min-h-full flex-col">
      <SiteHeader />
      <main className="flex-1">
        <section className="mx-auto grid w-full max-w-6xl items-center gap-12 px-5 py-16 lg:grid-cols-[1.05fr_0.95fr] lg:py-20">
          <div>
            <p className="mb-4 inline-flex rounded-full border border-white/10 bg-white/5 px-3 py-1 text-xs font-medium tracking-wide text-zinc-300">
              Native SwiftUI · macOS 14+
            </p>
            <h1 className="max-w-xl text-4xl font-semibold tracking-tight text-white sm:text-5xl">
              Watch every coding agent from the menu bar.
            </h1>
            <p className="mt-5 max-w-xl text-lg leading-8 text-zinc-400">
              Lookout is a native macOS menu bar app for Claude Code, Codex, and GitHub
              Copilot CLI. It tracks running, waiting, and finished sessions, lets you
              approve or deny tool calls from one unified queue, and jumps straight back
              to the right terminal.
            </p>
            <div className="mt-8 flex flex-wrap gap-3">
              <a
                href="https://github.com/sampathmora/agent-bar"
                className="rounded-full bg-white px-5 py-2.5 text-sm font-semibold text-zinc-950 transition hover:bg-zinc-200"
              >
                View on GitHub
              </a>
              <a
                href="#quick-start"
                className="rounded-full border border-white/12 bg-white/5 px-5 py-2.5 text-sm font-semibold text-white transition hover:bg-white/10"
              >
                Quick Start
              </a>
            </div>
            <dl className="mt-10 grid max-w-lg grid-cols-3 gap-3 text-sm">
              <div className="rounded-2xl border border-white/8 bg-white/4 px-3 py-3">
                <dt className="text-zinc-500">Agents</dt>
                <dd className="mt-1 font-medium">Claude · Codex · Copilot</dd>
              </div>
              <div className="rounded-2xl border border-white/8 bg-white/4 px-3 py-3">
                <dt className="text-zinc-500">Scan</dt>
                <dd className="mt-1 font-medium">Every 2 seconds</dd>
              </div>
              <div className="rounded-2xl border border-white/8 bg-white/4 px-3 py-3">
                <dt className="text-zinc-500">Popover</dt>
                <dd className="mt-1 font-medium">420 × 640</dd>
              </div>
            </dl>
          </div>
          <div id="demo">
            <LookoutDemo />
          </div>
        </section>

        <section id="features" className="mx-auto w-full max-w-6xl px-5 py-16">
          <p className="text-xs font-semibold uppercase tracking-[0.18em] text-amber-300">
            Features
          </p>
          <h2 className="mt-3 max-w-2xl text-3xl font-semibold tracking-tight">
            One lookout for three CLIs.
          </h2>
          <p className="mt-3 max-w-2xl text-zinc-400">
            Lookout sits in the menu bar, shows live session state at a glance, and keeps
            permission prompts in a single queue.
          </p>
          <div className="mt-10 grid gap-4 md:grid-cols-2 xl:grid-cols-3">
            {FEATURES.map((feature) => (
              <article key={feature.title} className="glass rounded-3xl p-5">
                <h3 className="text-lg font-semibold">{feature.title}</h3>
                <p className="mt-2 text-sm leading-6 text-zinc-400">{feature.body}</p>
              </article>
            ))}
          </div>
        </section>

        <section id="architecture" className="mx-auto w-full max-w-6xl px-5 py-16">
          <p className="text-xs font-semibold uppercase tracking-[0.18em] text-amber-300">
            How it works
          </p>
          <h2 className="mt-3 text-3xl font-semibold tracking-tight">
            Hooks, wrappers, and a process scanner feed one menu bar.
          </h2>
          <div className="mt-10 grid gap-4 lg:grid-cols-3">
            <FlowCard
              step="01"
              title="Claude Code / Codex / Copilot CLI"
              body="Claude Code can attach hooks. Codex and Copilot CLI are discovered by process scan (`codex`, `copilot`, `gh copilot`). Optional wrappers emit session_start and session_done."
            />
            <FlowCard
              step="02"
              title="agent-bridge and the scanner"
              body="agent-bridge writes newline-delimited JSON to lookout.sock, with a file fallback under Application Support. Independently, Lookout polls ps, lsof, ~/.claude/sessions, and tmux every two seconds."
            />
            <FlowCard
              step="03"
              title="Lookout menu bar"
              body="The MenuBarExtra popover pins waiting approvals, lists sessions, fires notifications, and jumps to Terminal, iTerm2, Ghostty, Warp, Cursor, VS Code, WezTerm, Alacritty, or tmux."
            />
          </div>
          <div className="glass mt-6 overflow-x-auto rounded-3xl p-5 font-mono text-[12px] leading-6 text-zinc-300">
            <pre>{`Claude Code / Codex / GitHub Copilot CLI
        │  hooks / wrappers / processes
        ▼
agent-bridge  ── Unix socket + files ──►  Lookout.app
~/Library/Application Support/Lookout/     MenuBarExtra UI
        ▲                                  Approval queue
        │                                  Notifications
Process & session scanner
ps / lsof / ~/.claude / ~/.codex
                                           │
                                           ▼
                               Terminal / iTerm2 / tmux
                               Ghostty / Warp / Cursor`}</pre>
          </div>
        </section>

        <section className="mx-auto w-full max-w-6xl px-5 py-8">
          <div className="glass rounded-3xl p-6">
            <h2 className="text-2xl font-semibold tracking-tight">Claude Code hooks</h2>
            <p className="mt-2 max-w-3xl text-sm leading-6 text-zinc-400">
              Lookout never edits Claude Code settings until you click Install Hooks &
              Wrappers. If Lookout is not running, the PermissionRequest hook exits
              without a decision and Claude Code keeps its own terminal prompt.
            </p>
            <div className="mt-6 overflow-x-auto">
              <table className="w-full min-w-[520px] text-left text-sm">
                <thead className="text-zinc-500">
                  <tr>
                    <th className="pb-3 font-medium">Event</th>
                    <th className="pb-3 font-medium">Role</th>
                  </tr>
                </thead>
                <tbody>
                  {HOOKS.map(([event, role]) => (
                    <tr key={event} className="border-t border-white/8">
                      <td className="py-2.5 font-mono text-[13px] text-zinc-200">{event}</td>
                      <td className="py-2.5 text-zinc-400">{role}</td>
                    </tr>
                  ))}
                </tbody>
              </table>
            </div>
          </div>
        </section>

        <section id="quick-start" className="mx-auto w-full max-w-6xl px-5 py-16">
          <p className="text-xs font-semibold uppercase tracking-[0.18em] text-amber-300">
            Quick Start
          </p>
          <h2 className="mt-3 text-3xl font-semibold tracking-tight">Build from source.</h2>
          <p className="mt-3 max-w-2xl text-zinc-400">
            Lookout requires macOS 14 Sonoma or later. Clone the repository and build
            locally with Swift Package Manager or XcodeGen.
          </p>
          <div className="mt-8 grid gap-4 lg:grid-cols-2">
            <CodeBlock
              caption="Clone"
              code={`git clone https://github.com/sampathmora/agent-bar.git
cd agent-bar`}
            />
            <CodeBlock caption="Swift Package" code={`swift build && swift test`} />
            <CodeBlock
              caption="App bundle"
              code={`./Scripts/build-app.sh
open dist/Lookout.app`}
            />
            <CodeBlock
              caption="XcodeGen"
              code={`xcodegen generate && open Lookout.xcodeproj`}
            />
          </div>
          <ol className="mt-8 grid gap-3 text-sm text-zinc-400 md:grid-cols-2">
            <li className="rounded-2xl border border-white/8 bg-white/4 px-4 py-3">
              1. Launch Lookout.app. The binoculars icon appears in the menu bar.
            </li>
            <li className="rounded-2xl border border-white/8 bg-white/4 px-4 py-3">
              2. Demo Mode is on by default. Open the popover to try sample sessions.
            </li>
            <li className="rounded-2xl border border-white/8 bg-white/4 px-4 py-3">
              3. Approve or deny a waiting session, then click a row to jump to its terminal.
            </li>
            <li className="rounded-2xl border border-white/8 bg-white/4 px-4 py-3">
              4. Turn Demo Mode off in Settings → General, then install hooks in Setup & Hooks.
            </li>
          </ol>
        </section>

        <section className="mx-auto w-full max-w-6xl px-5 py-16">
          <div className="flex flex-col gap-3 sm:flex-row sm:items-end sm:justify-between">
            <div>
              <p className="text-xs font-semibold uppercase tracking-[0.18em] text-amber-300">
                Design decisions
              </p>
              <h2 className="mt-3 text-3xl font-semibold tracking-tight">
                Taste choices behind the utility.
              </h2>
            </div>
            <a
              href="https://github.com/sampathmora/agent-bar/blob/main/DESIGN_DECISIONS.md"
              className="text-sm font-medium text-zinc-300 underline-offset-4 hover:text-white hover:underline"
            >
              Read DESIGN_DECISIONS.md
            </a>
          </div>
          <div className="mt-8 grid gap-4 md:grid-cols-2">
            {DECISIONS.map((decision) => (
              <article key={decision.title} className="rounded-3xl border border-white/8 bg-white/4 p-5">
                <h3 className="font-semibold">{decision.title}</h3>
                <p className="mt-2 text-sm leading-6 text-zinc-400">{decision.body}</p>
              </article>
            ))}
          </div>
        </section>
      </main>
      <SiteFooter />
    </div>
  );
}

function FlowCard({
  step,
  title,
  body,
}: {
  step: string;
  title: string;
  body: string;
}) {
  return (
    <article className="glass rounded-3xl p-5">
      <p className="font-mono text-xs text-amber-300">{step}</p>
      <h3 className="mt-3 text-lg font-semibold">{title}</h3>
      <p className="mt-2 text-sm leading-6 text-zinc-400">{body}</p>
    </article>
  );
}
