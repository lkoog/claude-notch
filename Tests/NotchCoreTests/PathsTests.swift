import Testing
@testable import NotchCore

@Test func pathsPointIntoDotClaude() {
    #expect(ClaudePaths.sessions.path.hasSuffix(".claude/sessions"))
    #expect(ClaudePaths.projects.path.hasSuffix(".claude/projects"))
}
