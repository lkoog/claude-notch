import Foundation

/// Paths the app reads from. Read-only: nothing here ever writes to ~/.claude.
public enum ClaudePaths {
    public static var home: URL {
        FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".claude")
    }
    public static var sessions: URL { home.appendingPathComponent("sessions") }
    public static var projects: URL { home.appendingPathComponent("projects") }
}
