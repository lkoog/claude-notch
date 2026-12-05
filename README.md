<p align="center"><img src="Resources/AppIcon.png" width="128" alt="Claude Notch icon"></p>

# Claude Notch

A tiny Dynamic-Island-style pill at the top of your Mac screen that shows **how many Claude Code sessions are running** and **roughly how much of your 5-hour usage limit you've used**. Hover to see details, click to pin it open.

Local only and read-only: it reads files Claude Code and the Claude desktop app already write on your Mac. No login, no network, no telemetry.

<!-- Screenshots: add docs/screenshots/collapsed.png and expanded.png (Cmd+Shift+4, then Space to grab a window). -->
| Collapsed | Expanded |
|---|---|
| <img width="230" height="39" alt="image" src="https://github.com/user-attachments/assets/a70201cc-a6ee-4db8-ad5e-722b62e87489" />
| !<img width="389" height="219" alt="image" src="https://github.com/user-attachments/assets/6dbe374e-3340-40f2-aae1-30f735277dac" />
|

## Features

- **Live session count**: green pulsing dot while any session is working, "N running" for every open Claude Code session (terminal or desktop app). Updates within about a second.
- **Session list**: project name, CLI or desktop, last activity, running or waiting for you.
- **Usage estimate**: tokens in the current 5h window, estimated % of your limit, and time until the window resets.
- **Real reading when available**: the latest plan usage the Claude desktop app saved (5h % and weekly %), with its age. Used to auto-calibrate the cap.
- **Stays out of the way**: only visible while the Claude desktop app runs, click-through everywhere except the pill, works on notched MacBooks and across all Spaces.
- **Settings** in the menu bar: show/hide, usage cap, launch at login.

## Install

1. Download `ClaudeNotch-<version>.zip` from [Releases](../../releases) and unzip it.
2. Move **ClaudeNotch.app** to `/Applications`.
3. The app isn't notarized yet, so macOS blocks the first launch. Open it once, then go to **System Settings → Privacy & Security**, scroll down and click **Open Anyway**. You only have to do this once.
   If macOS says the app is damaged, remove the download flag in Terminal: `xattr -dr com.apple.quarantine /Applications/ClaudeNotch.app`

Requires macOS 14 (Sonoma) or later, Apple Silicon or Intel.

## Build from source

Needs Swift 6 (Xcode or just the Command Line Tools: `xcode-select --install`).

```bash
git clone https://github.com/lkoog/claude-notch.git
cd claude-notch
make run       # builds build/ClaudeNotch.app and opens it
make test      # unit tests
make release   # universal app + build/ClaudeNotch-<version>.zip
```

Debug what the app sees without the UI:

```bash
build/ClaudeNotch.app/Contents/MacOS/ClaudeNotch --dump
```

## How it works

| What | Source | Reliability |
|---|---|---|
| Running sessions | `~/.claude/sessions/<pid>.json`, the registry Claude Code keeps per running process (folder, busy/idle) | Good. Undocumented format, so it's parsed leniently and dead or reused PIDs are filtered out. Falls back to counting `claude` processes. |
| Tokens used | `~/.claude/projects/**/*.jsonl` transcripts (`message.usage` on every reply), read incrementally | Exact for Claude Code. |
| % of limit | Tokens (input + output + cache writes) in the current 5h window ÷ a cap | **Estimate.** Anthropic doesn't publish limits in tokens, and claude.ai chat usage never appears locally. |
| Real % | `~/Library/Application Support/Claude/plan-usage-history.json`, saved by the desktop app now and then | Real, but often hours old. |

The 5h window is approximated the common way: it starts with the first message after the previous window ended, rounded down to the full hour.

Code layout: `Sources/NotchCore` holds the data logic (tested), `Sources/ClaudeNotch` holds the AppKit panel, the SwiftUI pill and the menu. Design decisions are in [CLAUDE.md](CLAUDE.md).

## Privacy

Claude Notch only reads the files listed above, never writes to them, and makes no network requests. Settings are stored in the app's own preferences (`io.koog.ClaudeNotch`).

## Limitations

- Usage % is an estimate. Set the cap in the menu bar to the point where you usually hit your limit, or let the auto cap learn it from the desktop app's readings.
- It relies on internal file formats of Claude Code and the Claude desktop app, which can change with any update.
- macOS only.

## License

[MIT](LICENSE)

## Disclaimer

Claude Notch is an independent personal project. It is not affiliated with, endorsed by, or supported by Anthropic. "Claude" is a trademark of Anthropic.
