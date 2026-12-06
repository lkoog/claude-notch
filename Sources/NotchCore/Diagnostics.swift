import Foundation

/// Plain-text report of everything the app reads, so a wrong-looking pill can be checked by hand.
public enum Diagnostics {
    public static func report(extra: [String] = [], now: Date = Date()) -> String {
        var out: [String] = []
        let fmt = ISO8601DateFormatter()
        fmt.timeZone = .current
        func t(_ d: Date?) -> String { d.map { fmt.string(from: $0) } ?? "–" }

        out.append("Claude Notch diagnostics, \(t(now))")
        out += extra
        out.append("")

        out.append("## Session registry (\(ClaudePaths.sessions.path))")
        let files = (try? FileManager.default.contentsOfDirectory(at: ClaudePaths.sessions, includingPropertiesForKeys: nil)) ?? []
        if files.isEmpty { out.append("no files (no Claude Code session running, or folder missing)") }
        for url in files.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) where url.pathExtension == "json" {
            guard let data = try? Data(contentsOf: url), let s = SessionReader.parse(data) else {
                out.append("\(url.lastPathComponent): unreadable"); continue
            }
            let alive = ProcessProbe.isAlive(s.pid, startedAt: s.startedAt)
            out.append("\(url.lastPathComponent): \(s.projectName) [\(s.entrypoint)] \(s.activity.rawValue), "
                       + "started \(t(s.startedAt)), process start \(t(ProcessProbe.processStart(s.pid))) -> \(alive ? "COUNTED" : "ignored (process gone or PID reused)")")
        }
        out.append("")

        out.append("## Usage (\(ClaudePaths.projects.path))")
        let reader = UsageReader()
        let u = reader.refresh(cap: 1, now: now)
        if let start = u.windowStart {
            out.append("current window \(t(start)) → \(t(u.resetAt)): \(u.tokens) counted tokens, \(u.cacheReadTokens) cache reads")
        } else {
            out.append("no active 5h window: no Claude Code reply in the last 5h (claude.ai and desktop chats don't appear here)")
        }
        out.append("")

        out.append("## Claude app reading (\(PlanReading.defaultURL.path))")
        if let r = PlanReading.load() {
            let local = reader.tokens(at: r.date, now: now)
            out.append("latest: \(r.fiveHourPercent)% of 5h, \(r.weeklyPercent.map { "\($0)%" } ?? "–") of week, saved \(t(r.date))")
            out.append("local tokens at that moment: \(local.map(String.init) ?? "unknown (outside kept history)"), "
                       + "implied cap: \(local.flatMap { r.impliedCap(tokensAtReading: $0) }.map(String.init) ?? "– (needs ≥5% and some Claude Code tokens at that moment)")")
        } else {
            out.append("file missing or unreadable")
        }
        return out.joined(separator: "\n")
    }
}
