# Claude Notch

A small dark pill at the top-center of the Mac screen (notch / Dynamic Island style) that shows how many Claude Code sessions are running and an **estimated** share of your 5h usage limit. Hover to expand (session list, tokens, reset time); click to pin it open. Settings are in the menu-bar capsule icon.

## Run

Needs macOS 14+ and Swift (Xcode Command Line Tools are enough).

```bash
make run     # builds build/ClaudeNotch.app and opens it
make test    # unit tests
build/ClaudeNotch.app/Contents/MacOS/ClaudeNotch --dump   # print what the app sees
```

The pill is only visible while the Claude desktop app is running.

## How it works

- `Sources/NotchCore`: reads `~/.claude/sessions/*.json` (live sessions) and `~/.claude/projects/**/*.jsonl` (token usage), read-only, nothing leaves the Mac.
- `Sources/ClaudeNotch`: AppKit `NSPanel` overlay + SwiftUI pill + menu-bar settings.
- Usage % is an estimate: Anthropic doesn't expose plan limits locally, so tokens in the current 5h window are compared to a cap you set.
