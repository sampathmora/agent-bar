# Lookout

Lookout is a native macOS menu bar app for monitoring and controlling AI coding agents: **Claude Code**, **Codex**, and **GitHub Copilot CLI**.

It sits in the menu bar, shows live session state at a glance, and lets you approve or deny pending tool calls without hunting through terminal tabs.

Requires macOS 14 Sonoma or later.

## Features

- `MenuBarExtra` popover with a glanceable icon: live count, amber attention dot when any session is waiting, subdued icon when idle
- Unified permission queue across agents, with **Approve**, **Deny**, and **Open Terminal**
- Process and registry scanner for sessions that do not have hooks installed yet
- Local Unix-domain socket plus file-backed IPC under `~/Library/Application Support/Lookout/`
- `agent-bridge` helper for Claude Code hooks and optional Codex / Copilot wrappers
- Jump-to-terminal for Terminal.app, iTerm2, Ghostty, Warp, Cursor, VS Code, WezTerm, Alacritty, and tmux
- Native notifications with Approve / Deny / Open Terminal actions
- Demo Mode with realistic sample sessions so the UI can be evaluated immediately
- Launch at Login via `SMAppService`
- Keyboard shortcuts: `⌘1`–`⌘9` jump to a visible session, filter pills by agent or status

## Architecture

```
┌──────────────────────────────┐
│  Claude Code / Codex /       │
│  GitHub Copilot CLI          │
└──────────────┬───────────────┘
               │ hooks / wrappers / processes
               ▼
┌──────────────────────────────┐     Unix socket + files
│  agent-bridge                │ ─────────────────────────┐
│  ~/Library/Application       │                          │
│  Support/Lookout/            │                          │
└──────────────────────────────┘                          ▼
                                               ┌─────────────────────┐
┌──────────────────────────────┐               │  Lookout.app        │
│  Process & session scanner   │ ────────────► │  MenuBarExtra UI    │
│  ps / lsof / ~/.claude /     │               │  Approval queue     │
│  ~/.codex                    │               │  Notifications      │
└──────────────────────────────┘               └──────────┬──────────┘
                                                          │
                                                          ▼
                                               Terminal / iTerm2 / tmux
                                               Ghostty / Warp / Cursor
```

`LookoutCore` holds the domain model, providers, scanner, bridge protocol, hook merger, and terminal detection. The SwiftUI app and `agent-bridge` CLI both depend on that library.

### Domain model

Each `AgentSession` carries:

- `id`, `agentKind` (`.claudeCode`, `.codex`, `.copilotCLI`)
- `status` (`.running`, `.waitingForApproval`, `.done`, `.error`, `.idle`)
- `projectName`, `workingDirectory`, `gitBranch`, `summary`
- `pendingApproval` (tool name, command preview, risk: safe / write / shell)
- `terminalInfo` (terminal app, TTY, PID, window/tab hint)
- `startedAt`, `updatedAt`

Sessions are sorted with waiting-for-approval pinned first, then errors, running, idle, and recently done.

## Build and run

### Swift Package

```bash
swift build
swift test
./Scripts/build-app.sh
open dist/Lookout.app
```

`swift build` produces `.build/debug/Lookout` and `.build/debug/agent-bridge`. The helper script wraps the binary in `dist/Lookout.app` with `LSUIElement` so it stays in the menu bar.

### Xcode

```bash
xcodegen generate
open Lookout.xcodeproj
```

Then run the **Lookout** scheme. You can also build from the command line:

```bash
xcodegen generate
xcodebuild -scheme Lookout -configuration Debug -destination 'platform=macOS' build
```

## Using Lookout

1. Launch `Lookout.app`. The binoculars icon appears in the menu bar.
2. Demo Mode is on by default. Open the popover to see sample Claude Code, Codex, and Copilot CLI sessions, including a permission queue.
3. Approve or deny a waiting session, filter by agent or status, and click a row to jump to its terminal.
4. Turn Demo Mode off in Settings → General to watch real sessions.
5. Open Settings → Setup & Hooks to install the Claude Code hooks and shell wrappers.

`⌘1` through `⌘9` jump to the corresponding visible session. `⌘,` opens Settings. `⌘Q` quits.

## Hook setup

Lookout never edits Claude Code settings until you click **Install Hooks & Wrappers**. Install does four things:

1. Copies `agent-bridge` to `~/Library/Application Support/Lookout/bin/agent-bridge`
2. Backs up `~/.claude/settings.json` to `~/Library/Application Support/Lookout/backups/` and `~/.claude/settings.json.lookout-backup`
3. Merges Lookout hooks into the existing `hooks` object without removing hooks you already have
4. Writes optional wrappers for `claude`, `codex`, and `copilot` under `~/Library/Application Support/Lookout/wrappers/`

Installed Claude Code events:

| Event | Role |
| --- | --- |
| `SessionStart` | Records a new session |
| `PreToolUse` | Marks the session running and captures the tool preview |
| `PermissionRequest` | Holds the hook until you Approve or Deny in Lookout |
| `PostToolUse` | Marks the session running after a tool finishes |
| `Notification` | Attention signal for permission prompts and idle turns |
| `Stop` | Marks the turn idle |
| `SessionEnd` | Marks the session done |

If Lookout is not running, the `PermissionRequest` hook exits without a decision and Claude Code keeps its own terminal prompt.

Uninstall removes only Lookout hooks and wrappers. Other Claude Code settings stay in place.

### Codex and Copilot CLI

Those CLIs do not share Claude Code's hook model. Lookout still discovers them by process scan (`codex`, `copilot`, `gh copilot`) and maps each PID/TTY to a host terminal. The optional wrappers emit `session_start` / `session_done` around the real binary:

```bash
export PATH="$HOME/Library/Application Support/Lookout/wrappers:$PATH"
```

When a Copilot or Codex session is waiting and no hook is attached, **Open Terminal** is the reliable action; Approve / Deny still update Lookout's queue and notify the wrapper bridge when one is connected.

## Detection without hooks

Even before setup, Lookout polls every two seconds:

- `~/.claude/sessions/<pid>.json` for Claude Code cwd, status, and waiting reason, ignoring stale files whose PID is gone
- `ps` process table for `claude`, `codex`, and `copilot`
- `lsof` for each session's working directory
- process ancestry to identify the host terminal and TTY
- `tmux list-panes` when a session is inside tmux

## Project layout

```
Package.swift
project.yml
Sources/LookoutCore/     Domain, scanner, bridge, hooks
Sources/Lookout/         SwiftUI menu bar app
Sources/AgentBridge/     agent-bridge CLI
Tests/LookoutCoreTests/  Unit tests
Scripts/build-app.sh     Builds dist/Lookout.app
DESIGN_DECISIONS.md      Taste and design log
```

## Tests

```bash
swift test
```

Coverage includes session state transitions and sorting, approval protocol encoding, risk classification, process/TTY/terminal parsing, and idempotent hook install/uninstall.

## Website

The showcase site lives in [`website/`](website/). It is a Next.js App Router app. On Vercel, set **Root Directory** to `website`.

## Notes

Lookout is unsandboxed so it can inspect processes, read agent state directories, listen on a local socket, and focus terminal windows. The first jump to Terminal.app or iTerm2 may ask for Automation permission.
