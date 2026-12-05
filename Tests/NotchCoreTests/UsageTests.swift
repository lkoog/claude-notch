import Foundation
import Testing
@testable import NotchCore

private func line(_ ts: String, id: String = "m1", req: String = "r1", out: Int = 100) -> String {
    #"{"type":"assistant","timestamp":"\#(ts)","requestId":"\#(req)","message":{"id":"\#(id)","usage":{"input_tokens":2,"output_tokens":\#(out),"cache_creation_input_tokens":1000,"cache_read_input_tokens":5000}}}"#
}
private func date(_ s: String) -> Date { UsageEntry.parseDate(s)! }

@Test func parsesUsageLine() throws {
    let e = try #require(UsageEntry.parse(line: Substring(line("2026-12-05T16:44:35.515Z"))))
    #expect(e.counted == 1102)
    #expect(e.cacheRead == 5000)
    #expect(e.key == "m1|r1")
}

@Test func ignoresLinesWithoutUsage() {
    #expect(UsageEntry.parse(line: #"{"type":"user","message":{"content":"hi"}}"#) == nil)
    #expect(UsageEntry.parse(line: "{broken") == nil)
}

@Test func windowStartsAtHourOfFirstMessageAndResets() {
    let e = ["2026-12-05T10:20:00Z", "2026-12-05T12:00:00Z", "2026-12-05T15:30:00Z"].enumerated().map {
        UsageEntry.parse(line: Substring(line($0.element, id: "m\($0.offset)")))!
    }
    // At 14:00 the window is 10:00-15:00 with two messages.
    let a = UsageWindow.snapshot(entries: e, cap: 10_000, now: date("2026-12-05T14:00:00Z"))
    #expect(a.windowStart == date("2026-12-05T10:00:00Z"))
    #expect(a.resetAt == date("2026-12-05T15:00:00Z"))
    #expect(a.tokens == 2 * 1102)
    #expect(abs(a.fraction - 0.2204) < 0.0001)
    // At 15:10 the first window has expired and no new message yet: nothing used.
    #expect(UsageWindow.snapshot(entries: e, cap: 10_000, now: date("2026-12-05T15:10:00Z")).tokens == 0)
    // At 16:00 a new window started at 15:00.
    let c = UsageWindow.snapshot(entries: e, cap: 10_000, now: date("2026-12-05T16:00:00Z"))
    #expect(c.windowStart == date("2026-12-05T15:00:00Z"))
    #expect(c.tokens == 1102)
}

@Test func readerIsIncrementalAndDeduplicates() throws {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    let proj = dir.appendingPathComponent("-Users-x")
    try FileManager.default.createDirectory(at: proj, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: dir) }
    let file = proj.appendingPathComponent("s.jsonl")
    let now = Date()
    let ts = ISO8601DateFormatter().string(from: now.addingTimeInterval(-60))
    // Same reply logged twice (streamed chunks) + a half-written line.
    try (line(ts) + "\n" + line(ts) + "\n" + #"{"partial"#).write(to: file, atomically: true, encoding: .utf8)

    let reader = UsageReader(projectsDir: dir)
    #expect(reader.refresh(cap: 1_000_000, now: now).tokens == 1102)

    let h = try FileHandle(forWritingTo: file)
    try h.seekToEnd()
    try h.write(contentsOf: Data(("\n" + line(ts, id: "m2") + "\n").utf8))
    try h.close()
    #expect(reader.refresh(cap: 1_000_000, now: now).tokens == 2204)
}
