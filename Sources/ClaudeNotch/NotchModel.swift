import Foundation
import NotchCore
import Observation

/// Holds everything the pill shows and keeps it fresh.
/// Updates come from FSEvents (instant) plus a 1s timer as a safety net and for the reset countdown.
@MainActor @Observable
final class NotchModel {
    var sessions: [ClaudeSession] = []
    var usage: UsageSnapshot = .empty
    var now = Date()

    var runningCount: Int { sessions.count }
    var anyBusy: Bool { sessions.contains { $0.activity == .running } }

    private let usageReader = UsageReader()
    private var watcher: FileWatcher?
    private var timer: Timer?
    private var ticks = 0
    private let capProvider: () -> Int

    init(cap: @escaping () -> Int) {
        capProvider = cap
        refreshAll()
        watcher = FileWatcher(paths: [ClaudePaths.sessions, ClaudePaths.projects]) { [weak self] in
            MainActor.assumeIsolated { self?.refreshAll() }
        }
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
    }

    func refreshAll() {
        now = Date()
        let s = SessionReader.load()
        if s != sessions { sessions = s }
        let u = usageReader.refresh(cap: capProvider(), now: now)
        if u != usage { usage = u }
    }

    private func tick() {
        ticks += 1
        now = Date()
        let s = SessionReader.load()          // cheap: a handful of small files
        if s != sessions { sessions = s }
        if ticks % 5 == 0 {                   // transcripts: FSEvents normally covers this
            let u = usageReader.refresh(cap: capProvider(), now: now)
            if u != usage { usage = u }
        }
    }
}
