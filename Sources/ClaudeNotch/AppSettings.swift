import Foundation
import Observation

/// User settings, stored in the app's own UserDefaults (never in ~/.claude).
@MainActor @Observable
final class AppSettings {
    static let defaultCap = 1_000_000
    private let d = UserDefaults.standard

    /// Manual cap, used when auto-calibration is off or has no data yet.
    var cap: Int { didSet { d.set(cap, forKey: "cap") } }
    var showPill: Bool { didSet { d.set(showPill, forKey: "showPill") } }
    /// Derive the cap from the Claude app's real 5h reading (see PlanReading).
    var autoCap: Bool { didSet { d.set(autoCap, forKey: "autoCap") } }
    /// Last cap derived from a real reading; kept so it survives after the reading ages out.
    var calibratedCap: Int? { didSet { d.set(calibratedCap, forKey: "calibratedCap") } }
    var calibratedFrom: Date? { didSet { d.set(calibratedFrom, forKey: "calibratedFrom") } }

    /// A reading can only prove the cap is at least `implied`: the app's % also counts claude.ai
    /// usage we can't see, which makes implied caps too low, never too high. So auto mode only raises the cap.
    var effectiveCap: Int { autoCap ? max(cap, calibratedCap ?? 0) : cap }
    var usingCalibratedCap: Bool { autoCap && (calibratedCap ?? 0) > cap }

    init() {
        cap = d.object(forKey: "cap") as? Int ?? Self.defaultCap
        showPill = d.object(forKey: "showPill") as? Bool ?? true
        autoCap = d.object(forKey: "autoCap") as? Bool ?? true
        calibratedCap = d.object(forKey: "calibratedCap") as? Int
        calibratedFrom = d.object(forKey: "calibratedFrom") as? Date
    }
}
