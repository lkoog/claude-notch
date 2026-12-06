import Foundation
import NotchCore
import Observation

/// Holds everything the pill shows and keeps it fresh.
/// Updates come from FSEvents (instant) plus a 1s timer as a safety net and for the reset countdown.
@MainActor @Observable
final class NotchModel {
    var sessions: [ClaudeSession] = []
    var usage: UsageSnapshot = .empty
    var planReading: PlanReading?
    var now = Date()

    var runningCount: Int { sessions.count }
    var anyBusy: Bool { sessions.contains { $0.activity == .running } }

    private let settings: AppSettings
    private let usageReader = UsageReader()
    private var watcher: FileWatcher?
    private var timer: Timer?
    private var ticks = 0

    init(settings: AppSettings) {
        self.settings = settings
        refreshAll()
        watcher = FileWatcher(paths: [ClaudePaths.sessions, ClaudePaths.projects]) { [weak self] paths in
            MainActor.assumeIsolated { self?.filesChanged(paths) }
        }
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
    }

    func refreshAll() {
        now = Date()
        refreshSessions()
        refreshUsage()
    }

    /// FSEvents path: only re-read what changed, so a busy session doesn't trigger full scans.
    private func filesChanged(_ paths: [String]) {
        now = Date()
        if paths.contains(where: { $0.hasPrefix(ClaudePaths.sessions.path) }) { refreshSessions() }
        let transcripts = paths.filter { $0.hasSuffix(".jsonl") }.map { URL(fileURLWithPath: $0) }
        if !transcripts.isEmpty {
            usageReader.ingest(transcripts)
            updateUsageSnapshot()
        }
    }

    private func tick() {
        ticks += 1
        now = Date()
        refreshSessions()                      // cheap: a handful of small files
        if ticks % 30 == 0 {
            refreshUsage()                     // safety net: full scan in case an event was missed
        } else {
            updateUsageSnapshot()              // keeps the window/reset time current
        }
    }

    private func refreshSessions() {
        let s = SessionReader.load()
        if s != sessions { sessions = s }
    }

    private func refreshUsage() {
        _ = usageReader.refresh(cap: settings.effectiveCap, now: now)   // read new lines first
        refreshPlanReading()
        updateUsageSnapshot()
    }

    private func updateUsageSnapshot() {
        let u = usageReader.snapshot(cap: settings.effectiveCap, now: now)
        if u != usage { usage = u }
    }

    /// Picks up a new reading from the Claude app and re-derives the cap from it.
    private func refreshPlanReading() {
        let r = PlanReading.load()
        if r != planReading { planReading = r }
        guard let r, r.date != settings.calibratedFrom,
              let tokens = usageReader.tokens(at: r.date, now: now),
              let cap = r.impliedCap(tokensAtReading: tokens) else { return }
        settings.calibratedFrom = r.date
        settings.calibratedCap = max(settings.calibratedCap ?? 0, cap)   // keep the highest lower bound
    }
}
