import Foundation
import Observation

/// User settings, stored in the app's own UserDefaults (never in ~/.claude).
@MainActor @Observable
final class AppSettings {
    static let defaultCap = 1_000_000
    private let d = UserDefaults.standard

    var cap: Int { didSet { d.set(cap, forKey: "cap") } }
    var showPill: Bool { didSet { d.set(showPill, forKey: "showPill") } }

    init() {
        cap = d.object(forKey: "cap") as? Int ?? Self.defaultCap
        showPill = d.object(forKey: "showPill") as? Bool ?? true
    }
}
