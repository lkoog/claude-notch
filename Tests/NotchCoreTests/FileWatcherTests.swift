import Foundation
import Testing
@testable import NotchCore

/// "Done when": a new session must show up within 2 seconds. FSEvents should fire well under that.
@Test func watcherFiresQuicklyOnNewFile() async throws {
    let dir = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString).resolvingSymlinksInPath()
    try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
    defer { try? FileManager.default.removeItem(at: dir) }

    let fired = try await withCheckedThrowingContinuation { (c: CheckedContinuation<TimeInterval, Error>) in
        DispatchQueue.main.async {
            var done = false
            var watcher: FileWatcher?
            let start = Date()
            watcher = FileWatcher(paths: [dir]) { _ in
                guard !done else { return }
                done = true
                _ = watcher
                watcher = nil
                c.resume(returning: Date().timeIntervalSince(start))
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.2) {
                try? Data("{}".utf8).write(to: dir.appendingPathComponent("123.json"))
            }
            DispatchQueue.main.asyncAfter(deadline: .now() + 3) {
                if !done { done = true; c.resume(throwing: CancellationError()) }
            }
        }
    }
    #expect(fired < 2)
}
