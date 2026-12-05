import Foundation

/// Token usage of one API reply, taken from a transcript line.
public struct UsageEntry: Equatable, Sendable {
    public let key: String          // message.id + requestId, for de-duplication
    public let timestamp: Date
    public let counted: Int         // input + output + cache-write tokens (what we compare to the cap)
    public let cacheRead: Int       // shown separately, not counted

    /// Parses one jsonl line. Returns nil for lines without usage data.
    public static func parse(line: Substring) -> UsageEntry? {
        // Cheap pre-filter: most lines (user turns, tool results) have no usage block.
        guard line.contains("\"usage\""),
              let obj = try? JSONSerialization.jsonObject(with: Data(line.utf8)) as? [String: Any],
              let msg = obj["message"] as? [String: Any],
              let usage = msg["usage"] as? [String: Any],
              let ts = obj["timestamp"] as? String,
              let date = parseDate(ts) else { return nil }
        func int(_ k: String) -> Int { (usage[k] as? NSNumber)?.intValue ?? 0 }
        let id = (msg["id"] as? String) ?? ""
        let req = (obj["requestId"] as? String) ?? ""
        return UsageEntry(
            key: id.isEmpty && req.isEmpty ? (obj["uuid"] as? String ?? ts) : "\(id)|\(req)",
            timestamp: date,
            counted: int("input_tokens") + int("output_tokens") + int("cache_creation_input_tokens"),
            cacheRead: int("cache_read_input_tokens")
        )
    }

    // ISO8601DateFormatter is thread-safe and expensive to create, so build it once.
    nonisolated(unsafe) private static let fractional: ISO8601DateFormatter = {
        let f = ISO8601DateFormatter()
        f.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return f
    }()
    nonisolated(unsafe) private static let whole = ISO8601DateFormatter()

    static func parseDate(_ s: String) -> Date? {
        fractional.date(from: s) ?? whole.date(from: s)
    }
}

/// What the pill shows about usage. `fraction` is an ESTIMATE against a user-set cap.
public struct UsageSnapshot: Equatable, Sendable {
    public let windowStart: Date?
    public let resetAt: Date?
    public let tokens: Int
    public let cacheReadTokens: Int
    public let cap: Int

    public var fraction: Double { cap > 0 ? min(Double(tokens) / Double(cap), 1) : 0 }
    public static let empty = UsageSnapshot(windowStart: nil, resetAt: nil, tokens: 0, cacheReadTokens: 0, cap: 0)
}

public enum UsageWindow {
    public static let length: TimeInterval = 5 * 3600

    /// Approximates Claude's 5h limit window: a window starts at the first message after the
    /// previous one expired, rounded down to the full hour. Anthropic does not publish the exact rule.
    public static func snapshot(entries: [UsageEntry], cap: Int, now: Date = Date()) -> UsageSnapshot {
        var start: Date?
        for e in entries.sorted(by: { $0.timestamp < $1.timestamp }) where e.timestamp <= now {
            if let s = start, e.timestamp < s.addingTimeInterval(length) { continue }
            start = floorToHour(e.timestamp)
        }
        guard let s = start, now < s.addingTimeInterval(length) else {
            return UsageSnapshot(windowStart: nil, resetAt: nil, tokens: 0, cacheReadTokens: 0, cap: cap)
        }
        let inWindow = entries.filter { $0.timestamp >= s && $0.timestamp <= now }
        return UsageSnapshot(
            windowStart: s,
            resetAt: s.addingTimeInterval(length),
            tokens: inWindow.reduce(0) { $0 + $1.counted },
            cacheReadTokens: inWindow.reduce(0) { $0 + $1.cacheRead },
            cap: cap
        )
    }

    static func floorToHour(_ d: Date) -> Date {
        let t = d.timeIntervalSince1970
        return Date(timeIntervalSince1970: t - t.truncatingRemainder(dividingBy: 3600))
    }
}

/// Reads transcripts incrementally: remembers how far each file was read and only parses new lines.
public final class UsageReader {
    private let projectsDir: URL
    private var offsets: [String: UInt64] = [:]
    private var entries: [String: UsageEntry] = [:]
    /// Keep two windows of history, enough to find where the current window started.
    private let horizon: TimeInterval = 2 * UsageWindow.length

    public init(projectsDir: URL = ClaudePaths.projects) { self.projectsDir = projectsDir }

    /// Full pass: finds every recently modified transcript and reads its new lines.
    public func refresh(cap: Int, now: Date = Date()) -> UsageSnapshot {
        let cutoff = now.addingTimeInterval(-horizon)
        for file in jsonlFiles(modifiedAfter: cutoff) { readNewLines(file) }
        entries = entries.filter { $0.value.timestamp >= cutoff }
        return snapshot(cap: cap, now: now)
    }

    /// Cheap pass for file-change events: reads only the given transcripts.
    public func ingest(_ files: [URL]) {
        for f in files where f.pathExtension == "jsonl" { readNewLines(f) }
    }

    public func snapshot(cap: Int, now: Date = Date()) -> UsageSnapshot {
        UsageWindow.snapshot(entries: Array(entries.values), cap: cap, now: now)
    }

    /// Tokens counted in the window that was active at `date`, using entries already read.
    /// nil if `date` is older than the kept history (then we can't tell).
    public func tokens(at date: Date, now: Date = Date()) -> Int? {
        guard date >= now.addingTimeInterval(-horizon) else { return nil }
        let snap = UsageWindow.snapshot(entries: Array(entries.values), cap: 0, now: date)
        return snap.windowStart == nil ? nil : snap.tokens
    }

    private func jsonlFiles(modifiedAfter cutoff: Date) -> [URL] {
        let keys: [URLResourceKey] = [.contentModificationDateKey, .isRegularFileKey]
        guard let e = FileManager.default.enumerator(at: projectsDir, includingPropertiesForKeys: keys) else { return [] }
        var out: [URL] = []
        for case let url as URL in e where url.pathExtension == "jsonl" {
            let v = try? url.resourceValues(forKeys: Set(keys))
            if v?.isRegularFile == true, let m = v?.contentModificationDate, m >= cutoff { out.append(url) }
        }
        return out
    }

    private func readNewLines(_ url: URL) {
        guard let h = try? FileHandle(forReadingFrom: url) else { return }
        defer { try? h.close() }
        var offset = offsets[url.path] ?? 0
        if let size = try? h.seekToEnd(), size < offset { offset = 0 }  // file was rewritten
        try? h.seek(toOffset: offset)
        guard let data = try? h.readToEnd(), !data.isEmpty,
              let lastNewline = data.lastIndex(of: UInt8(ascii: "\n")) else { return }
        // Only consume complete lines; a half-written last line is read next time.
        let complete = data[data.startIndex...lastNewline]
        offsets[url.path] = offset + UInt64(complete.count)
        let text = String(decoding: complete, as: UTF8.self)
        for line in text.split(separator: "\n") {
            if let entry = UsageEntry.parse(line: line) { entries[entry.key] = entry }
        }
    }
}
