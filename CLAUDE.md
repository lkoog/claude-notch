# Claude Notch

## Purpose
A small always-on-top pill at the top-center of the Mac screen (like the iPhone Dynamic Island / notch). It shows (1) whether Claude sessions are currently running and how many, and (2) how much of my Claude usage limit is used. Personal tool first; maybe published later.

## Stack
- Native macOS: Swift + SwiftUI, with an AppKit NSPanel for the floating overlay
- Built with SwiftPM + `scripts/bundle.sh` (no Xcode needed, Command Line Tools are enough)
- Layout: `Sources/NotchCore` (data logic, tested), `Sources/ClaudeNotch` (UI), `Tests/NotchCoreTests` (Swift Testing)
- Data: read local files only (Claude Code transcripts in ~/.claude/projects/*.jsonl, plus hooks), no cloud, no login
- Hosting: none (local app); distribution later via signed .dmg

## Commands
- Run: `make run` (builds build/ClaudeNotch.app and opens it)
- Test: `make test`
- Build: `make build` (debug) / `make app` (release .app bundle) / `make release` (universal .app + zip in build/)
- Icon: `make icon` regenerates Resources/AppIcon.icns from scripts/make-icon.swift
- Version: bump `VERSION`; build number = git commit count

## Conventions
- Keep it simple; no extra dependencies without a reason.
- Small commits, one change at a time.
- Read-only access to ~/.claude; never write there, never send data anywhere.
- Secrets only in .env (never commit); keep .env.example up to date.

## Decisions
- Running sessions come from `~/.claude/sessions/<pid>.json` (Claude Code's live registry: cwd, status busy/idle, updatedAt). Undocumented format: parse leniently, drop files whose PID is dead, fall back to counting `claude` processes if the folder disappears. busy = "running", idle = "waiting"; the pill's count is all live sessions.
- No hooks: they would need writes to ~/.claude, and the registry already gives start/stop/status.
- Usage = input + output + cache-write tokens from transcript `message.usage`, de-duplicated by message.id + requestId. Cache reads are shown but not counted (about 95% of volume, much cheaper).
- 5h window approximation: starts at the first message after the previous window expired, floored to the hour. Default cap 1M tokens, user-adjustable in the menu bar.
- Live updates: FSEvents on sessions/ and projects/ (0.3s latency) plus a 1s timer for sessions and the countdown. Transcripts are read incrementally by byte offset.
- Overlay: one fixed-size borderless NSPanel at status-bar level, click-through except over the pill (hover tracked with global/local mouse monitors, no Accessibility permission needed). Shown only while `com.anthropic.claudefordesktop` runs.
- Real reading: the Claude desktop app saves occasional samples (about daily) of the true 5h % (`fh`) and weekly % (`sd`) in `~/Library/Application Support/Claude/plan-usage-history.json` (undocumented). The pill shows the latest one with its age. Implied cap = local tokens in the window at that moment ÷ the reading's %, only if the reading is ≥5%. Because the app's % includes usage we can't see, an implied cap is only a lower bound: auto mode keeps the highest one and uses max(manual cap, learned cap), so it can only raise the cap. (A single late-night reading once produced 92k and made the bar useless.) Caveat: the app's % also includes claude.ai chat usage that local transcripts can't see, so a calibrated cap can come out too low. No live fetch from claude.ai (would need the login, breaks "local only").
- Notched MacBooks: pill width is at least notch width + 170pt and the header matches the notch height, so content flanks the camera (from NSScreen.auxiliaryTopLeft/RightArea).
- Release: universal binary built per triple and merged with lipo (multi `--arch` needs full Xcode). Ad-hoc signed with hardened runtime; set SIGN_IDENTITY for a Developer ID. Not notarized yet (needs a paid Apple Developer account).
- Session liveness also compares the process start time with the session's startedAt, because macOS reuses PIDs.
- File events re-read only the changed transcripts; a full scan runs every 30s as a safety net.
- Launch at login is registered once on the first launch of the built .app (user can turn it off in the menu); the pill only shows while the Claude app runs, so the app itself must already be running.
- Debugging: menu → Diagnostics… (or `ClaudeNotch --dump`) writes a report to ~/Library/Logs/ClaudeNotch/diagnostics.txt: each session file and whether it's counted, the current window, the Claude app reading, cap and login-item state.
- Settings live in the app's own UserDefaults (`io.koog.ClaudeNotch`). Launch at login via SMAppService, only works from the built .app.
- No official local API exposes plan limit usage: the limit status is an estimate (tokens in the current 5h window vs a configurable cap) and must be labeled as such.

## Out of scope (v1)
- Windows/Linux, cloud sync, notifications, controlling sessions.

## After opening a PR: start the independent check

- Right after opening a PR in this repo (and after pushing new commits to an open PR), start the independent check in a **fresh session**, never in the session that wrote the PR:
  `create_session` with `source_url` = this repo, `source_revision` = the PR branch, `title` = "Verify <repo>#<n>", `permission_mode` "auto",
  prompt: "You are the pr-verifier. Follow `agents/pr-verifier.md` from lkoog/claude-config (main) exactly: attach lkoog/claude-config with add_repo (access "read") first. Check lkoog/<repo>#<n>, head SHA <sha>. Never merge, push, commit or publish."
- Don't wait for the result; tell Lukas the check is running. If `create_session` isn't available (e.g. a local session on the Mac), say so in the PR description; the daily PR-orchestrator run catches it.
- Lukas merges only once the PR has the `verified` label. `changes-requested` means: fix first, then a new check.
