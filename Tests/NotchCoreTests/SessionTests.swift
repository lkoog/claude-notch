import Foundation
import Testing
@testable import NotchCore

private let busy = #"{"pid":6374,"sessionId":"abc","cwd":"/Users/x/dev/claude-notch","name":"claude-notch-17","entrypoint":"claude-desktop","status":"busy","updatedAt":1796496248423}"#
private let idle = #"{"pid":2166,"sessionId":"def","cwd":"/Users/x","status":"idle","updatedAt":1796495598027}"#

@Test func parsesBusySession() throws {
    let s = try #require(SessionReader.parse(Data(busy.utf8)))
    #expect(s.id == "abc")
    #expect(s.activity == .running)
    #expect(s.projectName == "claude-notch")
    #expect(s.lastActivity == Date(timeIntervalSince1970: 1796496248.423))
}

@Test func idleMapsToWaitingAndNewerTranscriptWins() throws {
    let later = Date(timeIntervalSince1970: 1796499999)
    let s = try #require(SessionReader.parse(Data(idle.utf8), transcriptModified: later))
    #expect(s.activity == .waiting)
    #expect(s.lastActivity == later)
}

@Test func rejectsGarbage() {
    #expect(SessionReader.parse(Data("not json".utf8)) == nil)
    #expect(SessionReader.parse(Data(#"{"sessionId":"x"}"#.utf8)) == nil)
}

@Test func loadSkipsDeadPids() throws {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: dir) }
    try Data(busy.utf8).write(to: dir.appendingPathComponent("6374.json"))
    try Data(idle.utf8).write(to: dir.appendingPathComponent("2166.json"))
    try Data("key".utf8).write(to: dir.appendingPathComponent("6374.abc.key"))
    let sessions = SessionReader.load(sessionsDir: dir, projectsDir: dir, isAlive: { pid, _ in pid == 6374 })
    #expect(sessions.map(\.id) == ["abc"])
}

@Test func transcriptPathMatchesClaudeCodeSlug() {
    let url = SessionReader.transcriptURL(projectsDir: URL(fileURLWithPath: "/p"),
                                          cwd: "/Users/koogl/Documents/ClaudeCode/10 - koog.io", sessionId: "s1")
    #expect(url.path == "/p/-Users-koogl-Documents-ClaudeCode-10---koog-io/s1.jsonl")
}

@Test func reusedPidIsNotAlive() {
    let me = ProcessInfo.processInfo.processIdentifier
    #expect(ProcessProbe.isAlive(me, startedAt: Date()))                          // registered after start
    #expect(!ProcessProbe.isAlive(me, startedAt: Date(timeIntervalSince1970: 0))) // file older than process
}
