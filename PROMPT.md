Build a small macOS app: Claude Notch.

GOAL
A minimal always-visible pill at the top-center of my Mac screen (like the iPhone Dynamic Island). It shows whether Claude sessions are running right now and how much of my Claude usage limit I have used. Personal use first, maybe published later. Single user, no login.

MUST-HAVES (v1)
1. Floating pill at top-center, above other windows (all Spaces), visible only while the Claude desktop app is running.
2. Collapsed state: dot (idle/running) + number of running sessions + small usage bar.
3. Expanded state on hover/click: list of running sessions (project name, last activity, running/waiting) and usage details (tokens used in current 5h window, estimated % of limit, time until reset).
4. Updates live (file watching, not manual refresh).
5. Settings: usage cap value, show/hide, launch at login.

NOT IN v1
- Controlling or starting sessions, notifications, Windows/Linux, accounts, analytics.

PLATFORM & STACK
macOS (Apple Silicon). Proposal: Swift + SwiftUI with an AppKit NSPanel for the overlay. If you see a simpler option, say so in 2 lines.

DATA
Local only, read-only. Sources to investigate: ~/.claude/projects/*.jsonl (transcripts with token usage), Claude Code hooks (e.g. session start/stop events), process detection. First verify what is actually available on this machine and tell me what you find. Be honest: if exact plan-limit usage is not available locally, estimate it and label it "estimated".

LOOK & FEEL
Dark, pill-shaped, smooth expand animation, notch-like. Minimal, no clutter.

DONE WHEN
I start two Claude sessions and the pill shows "2 running" within 2 seconds, and the usage bar changes while they work.

WORKING STYLE
- First do a short feasibility check of the data sources (what exists, what is reliable), then propose a plan (max 10 lines) and wait for my OK.
- Then build in small steps, commit after each.
- Fill in CLAUDE.md (run/test/build commands, decisions) as you go.
