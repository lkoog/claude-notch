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
        watcher = FileWatcher(paths: [ClaudePaths.sessions, ClaudePaths.projects]) { [weak self] in
            MainActor.assumeIsolated { self?.refreshAll() }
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

    private func tick() {
        ticks += 1
        now = Date()
        refreshSessions()                     // cheap: a handful of small files
        if ticks % 5 == 0 { refreshUsage() }  // transcripts: FSEvents normally covers this
    }

    private func refreshSessions() {
        let s = SessionReader.load()
        if s != sessions { sessions = s }
    }

    private func refreshUsage() {
        _ = usageReader.refresh(cap: settings.effectiveCap, now: now)   // read new lines first
        refreshPlanReading()
        let u = usageReader.refresh(cap: settings.effectiveCap, now: now)
        if u != usage { usage = u }
    }

    /// Picks up a new reading from the Claude app and re-derives the cap from it.
    private func refreshPlanReading() {
        let r = PlanReading.load()
        if r != planReading { planReading = r }
        guard let r, r.date != settings.calibratedFrom,
              let tokens = usageReader.tokens(at: r.date, now: now),
              let cap = r.impliedCap(tokensAtReading: tokens) else { return }
        settings.calibratedCap = cap
        settings.calibratedFrom = r.date
    }
}
