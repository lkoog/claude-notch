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
- Build: `make build` (debug) / `make app` (release .app bundle)

## Conventions
- Keep it simple; no extra dependencies without a reason.
- Small commits, one change at a time.
- Read-only access to ~/.claude; never write there, never send data anywhere.
- Secrets only in .env (never commit); keep .env.example up to date.

## Decisions
- No official local API exposes plan limit usage: the limit status is an estimate (tokens in the current 5h window vs a configurable cap) and must be labeled as such.

## Out of scope (v1)
- Windows/Linux, cloud sync, notifications, controlling sessions.
