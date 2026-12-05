import Foundation

/// A real plan-usage reading saved by the Claude desktop app in
/// ~/Library/Application Support/Claude/plan-usage-history.json.
/// The app writes a sample only now and then (roughly daily), so this is a calibration point,
/// not a live value. Undocumented format: parsed leniently.
public struct PlanReading: Equatable, Sendable {
    public let date: Date
    public let fiveHourPercent: Int
    public let weeklyPercent: Int?

    public static var defaultURL: URL {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent("Library/Application Support/Claude/plan-usage-history.json")
    }

    /// Latest sample in the file, or nil if the file is missing or unreadable.
    public static func latest(from data: Data) -> PlanReading? {
        guard let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let samples = obj["samples"] as? [[String: Any]] else { return nil }
        let readings: [PlanReading] = samples.compactMap { s in
            guard let t = (s["t"] as? NSNumber)?.doubleValue,
                  let u = s["u"] as? [String: Any],
                  let fh = (u["fh"] as? NSNumber)?.intValue else { return nil }
            return PlanReading(date: Date(timeIntervalSince1970: t / 1000),
                               fiveHourPercent: fh,
                               weeklyPercent: (u["sd"] as? NSNumber)?.intValue)
        }
        return readings.max { $0.date < $1.date }
    }

    public static func load(url: URL = defaultURL) -> PlanReading? {
        guard let data = try? Data(contentsOf: url) else { return nil }
        return latest(from: data)
    }

    /// Cap implied by this reading: tokens counted locally at that moment ÷ the app's 5h percentage.
    /// Needs at least 5% so rounding of the percentage doesn't swing the result too much.
    public func impliedCap(tokensAtReading: Int) -> Int? {
        guard fiveHourPercent >= 5, tokensAtReading > 0 else { return nil }
        return Int(Double(tokensAtReading) / (Double(fiveHourPercent) / 100))
    }
}
