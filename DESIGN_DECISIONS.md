# Design Decisions

Running log of taste and design choices that were not specified in the product prompt.

## App Name

- **Decision**: App Name
- **Chosen**: **Lookout**. The menu bar metaphor is a lookout watching several agents at once. The name is short enough for a status item, a support directory, and the `agent-bridge` helper, and it does not collide with Claude, Codex, or Copilot branding.
- **Other options considered**:
  - **AgentBar**: descriptive, but generic and easy to confuse with unrelated agent launchers.
  - **Helmsman**: distinctive, but implies steering the agent rather than watching and approving.
  - **Conductor**: suggests orchestration and launching sessions, which this app does not do.

## Menu Bar Icon & Badge Style

- **Decision**: Menu Bar Icon & Badge Style
- **Chosen**: SF Symbol `binoculars` / `binoculars.fill`, a numeric live-count (running + waiting), and a 7pt amber dot when any session is waiting or in error. Idle state drops the count and slightly reduces opacity. This stays readable in a crowded menu bar and does not rely on color alone.
- **Other options considered**:
  - Template icon with a numeric badge overlay like Mail: more “system”, but harder to draw cleanly inside `MenuBarExtra`’s label.
  - Per-agent colored dots: glanceable for agent mix, noisy when several sessions run.
  - Animated pulse while running: noticeable, but distracting for a background utility.

## Popover Grouping & Information Density

- **Decision**: Popover Grouping & Information Density
- **Chosen**: Fixed 420×640 popover. Permission queue is a dedicated amber section at the top, capped and scrollable so the session list stays visible. Remaining sessions are a single sorted list (waiting, error, running, idle, done) rather than nested agent folders. Each row shows agent, project, summary, branch, terminal, and relative time. Filter pills sit on two rows between the queue and the list so every agent and status stays reachable.
- **Other options considered**:
  - Group by agent first: matches the three products, but buries a waiting Copilot session under a collapsed header.
  - Compact one-line rows: more sessions visible, less room for the command preview that approvals need.
  - Separate windows per session: more native for inspectors, worse for a menu bar glance.

## Session Detection Strategy

- **Decision**: Session Detection Strategy
- **Chosen**: Hybrid. A 2-second poll reads Claude Code’s `~/.claude/sessions/<pid>.json` registry (with PID liveness checks), scans `ps` for `claude` / `codex` / `copilot` / `gh copilot`, resolves cwd via `lsof`, and overlays bridge events when hooks are installed. Codex `app-server` helpers are ignored so the daemon is not counted as a session.
- **Other options considered**:
  - Hooks only: accurate lifecycle events, invisible until the user installs setup.
  - Process scan only: works immediately, weak at waiting-for-approval without Claude’s registry `waiting` status.
  - FSEvents on transcript JSONL files: good for “busy vs idle”, expensive and brittle across agent versions.

## Cross-Agent Approval Bridge Protocol

- **Decision**: Cross-Agent Approval Bridge Protocol
- **Chosen**: Newline-delimited JSON over a Unix domain socket at `~/Library/Application Support/Lookout/lookout.sock`, with a file fallback (`events/`, `pending/`, `decisions/`) if the socket is down. Lifecycle kinds are `session_start`, `running`, `approval_request`, `approval_response`, `session_done`, plus `idle` and `error`. `PermissionRequest` is the blocking Claude hook; if Lookout is not listening, the hook exits with no decision so Claude’s own prompt remains.
- **Other options considered**:
  - HTTP on localhost: easier to debug with curl, larger attack surface and port collisions.
  - Distributed Notification Center only: simple on macOS, poor fit for a blocking approve/deny handshake.
  - Blocking every `PreToolUse`: would intercept auto-approved reads and fight Claude’s permission model.

## Terminal Jump Strategy

- **Decision**: Terminal Jump Strategy
- **Chosen**: Walk process ancestry to the host app, then use TTY-specific AppleScript for Terminal.app and iTerm2, `tmux select-window` / `select-pane` when a pane target is known, and `NSRunningApplication.activate()` for Ghostty, Warp, Cursor, VS Code, WezTerm, and Alacritty. Clicking a session row jumps; the approval card also has an explicit Open Terminal button.
- **Other options considered**:
  - Always activate the app without selecting a tab: reliable, often lands on the wrong session.
  - Accessibility APIs to click tabs: more precise for apps without AppleScript, fragile and permission-heavy.
  - Require tmux for exact jumps: excellent targeting, excludes people who do not use tmux.

## Notification Policy

- **Decision**: Notification Policy
- **Chosen**: Notify when a session newly enters waiting-for-approval, and when a session finishes after the first snapshot. Approval notifications include Approve, Deny, and Open Terminal actions. The first snapshot is silent so launching Lookout (or Demo Mode) does not fire a burst of alerts. Notifications can be turned off in Settings.
- **Other options considered**:
  - Notify on every tool call: too noisy for Claude Code’s PreToolUse volume.
  - Notify only when the menu bar popover is closed: misses the case where the user is in another Space.
  - Sound-only alerts: easy to miss in a quiet office, no actions.

## Risk Classification Rules

- **Decision**: Risk Classification Rules
- **Chosen**: Three badges. Read/search tools are **safe**. Edit/write/patch tools are **write**. Shell tools (`Bash`, `shell`, PowerShell) are **shell**. A destructive preview (`rm -rf`, `sudo`, force-push, `git reset --hard`, and similar) escalates an otherwise safe tool to shell. MCP tools default to write unless the preview looks destructive.
- **Other options considered**:
  - Two levels only (safe vs dangerous): simpler, hides the difference between editing a file and running a shell command.
  - Parse shell AST for risk: more accurate, too heavy for a menu bar preview.
  - Trust the agent’s own permission mode: inconsistent across Claude, Codex, and Copilot.

## Demo Mode Behavior

- **Decision**: Demo Mode Behavior
- **Chosen**: On by default on first launch so the approval queue, filters, and jump actions can be tried immediately. Demo Mode replaces live sessions with a curated set: three waiting approvals (Claude shell, Copilot shell without a hook, Codex write), two running sessions, and two recently finished sessions. Approve/Deny mutate the sample in place. A DEMO capsule stays visible in the header.
- **Other options considered**:
  - Off by default: honest empty state, poor first-run evaluation.
  - Overlay demo sessions on top of live ones: richer, confusing which rows are real.
  - Hidden debug menu: easy to miss.

## Packaging / Distribution Format

- **Decision**: Packaging / Distribution Format
- **Chosen**: Swift Package for `swift build` / `swift test`, XcodeGen `project.yml` for Xcode, and `Scripts/build-app.sh` that wraps the binary as `Lookout.app` with `LSUIElement`. The app is unsandboxed so it can scan processes, read agent state, and send Apple Events. No Mac App Store sandbox, no Sparkle updater in v1.
- **Other options considered**:
  - Xcode project only: familiar, weaker `swift test` story.
  - Sandboxed Mac App Store build: safer distribution, cannot do process scanning or AppleScript jumps without temporary exceptions that still fail review.
  - Homebrew cask first: good later, premature before the app exists.

## Claude Hook Set Beyond The Prompt

- **Decision**: Claude Hook Set Beyond The Prompt
- **Chosen**: Install the requested `PreToolUse`, `Notification`, `Stop`, and `PostToolUse` hooks, and also `SessionStart`, `SessionEnd`, and `PermissionRequest`. `PermissionRequest` is the event that actually fires when Claude is about to ask for permission and can return allow/deny. `Notification` / `permission_prompt` is delayed by about six seconds, so it is treated as a backup attention signal rather than the approval gate.
- **Other options considered**:
  - Only the four hooks named in the prompt: matches the brief literally, cannot unblock Claude from the menu bar at the moment permission is requested.
  - `PreToolUse` allow/deny for every tool: powerful, overrides Claude’s allowlists and prompts for harmless reads.
  - HTTP hooks to a local Lookout server: avoids a helper binary, still needs a listener and is harder to install as a one-line command hook.

## Codex And Copilot Control Surface

- **Decision**: Codex And Copilot Control Surface
- **Chosen**: Discover both by process scan. Optional wrappers emit start/done events. Approval from the menu bar is fully wired for Claude Code hooks; for Codex and Copilot, Approve/Deny update Lookout immediately and Open Terminal is the fallback when no hook is attached. Demo Mode still shows Codex and Copilot waiting states so the unified queue can be evaluated.
- **Other options considered**:
  - Reverse-engineer each CLI’s private approval IPC: brittle across releases.
  - Screen-scrape terminal prompts: fragile and invasive.
  - Omit Codex/Copilot until they ship Claude-style hooks: leaves the product Claude-only.

## Visual Language

- **Decision**: Visual Language
- **Chosen**: Native materials (`.ultraThinMaterial` popover, `.regularMaterial` approval cards), SF Symbols, system fonts, and three agent accent colors: Claude terracotta, Codex teal, Copilot indigo. Risk badges are small capsules. No custom illustration or third-party UI kit.
- **Other options considered**:
  - Opaque dark HUD: more “pro tool”, less at home in the macOS menu bar.
  - Match each vendor’s official palette exactly: recognizable, visually loud when mixed.
  - Monochrome only: calm, weaker agent scanning.

## Launch At Login Default

- **Decision**: Launch At Login Default
- **Chosen**: Off until the user opts in. A menu bar monitor is useful at login, but enabling it without consent is surprising, and `SMAppService` registration from an unsigned local build can fail.
- **Other options considered**:
  - On by default: better monitoring, rude on first launch.
  - Ask during first-run onboarding: clearer, extra modal for a small utility.
  - Login item via LaunchAgent plist: more control, more files to uninstall.

## Recently Finished Session Retention

- **Decision**: Recently Finished Session Retention
- **Chosen**: Keep done/error sessions for 15 minutes so a just-finished run is still visible, then drop them. Live sessions whose PID disappeared are converted to done rather than vanishing instantly.
- **Other options considered**:
  - Drop immediately on exit: tidy, easy to miss a completion.
  - Keep a full-day history: useful as a log, turns the popover into a transcript viewer.
  - Persist history to disk: survives relaunch, more state to manage.

## Helper Install Location

- **Decision**: Helper Install Location
- **Chosen**: Copy `agent-bridge` to `~/Library/Application Support/Lookout/bin/agent-bridge` and point Claude hooks at that absolute path. Hooks keep working if the app bundle moves, and uninstall does not need to hunt through PATH.
- **Other options considered**:
  - `/usr/local/bin`: convenient, needs extra permissions and pollutes PATH.
  - Run the helper from inside the app bundle: breaks if the user moves or deletes the app.
  - Inline shell one-liners in settings.json: no helper to install, unreadable and hard to version.

## Settings Window Structure

- **Decision**: Settings Window Structure
- **Chosen**: A standard Settings scene with two segments: General (Demo Mode, notifications, Launch at Login, live counts) and Setup & Hooks (status rows, install/uninstall, JSON preview). Setup is one click from the popover gear button.
- **Other options considered**:
  - All settings inside the popover: fewer windows, cramped for hook preview JSON.
  - First-run wizard: friendlier setup, extra flow to maintain.
  - Separate “Agents” tab per CLI: clearer later, empty until more per-agent options exist.
