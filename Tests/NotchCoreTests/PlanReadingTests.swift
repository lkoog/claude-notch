import Foundation
import Testing
@testable import NotchCore

@Test func picksLatestSampleAndComputesCap() throws {
    let json = #"{"version":2,"samples":[{"t":1796488348767,"org":"x","u":{"fh":11,"sd":8}},{"t":1796400000000,"org":"x","u":{"fh":0,"sd":3,"xu":0}}]}"#
    let r = try #require(PlanReading.latest(from: Data(json.utf8)))
    #expect(r.fiveHourPercent == 11)
    #expect(r.weeklyPercent == 8)
    #expect(r.date == Date(timeIntervalSince1970: 1796488348.767))
    #expect(r.impliedCap(tokensAtReading: 110_000) == 1_000_000)
}

@Test func noCapFromLowOrMissingReadings() {
    let r = PlanReading(date: Date(), fiveHourPercent: 2, weeklyPercent: nil)
    #expect(r.impliedCap(tokensAtReading: 50_000) == nil)
    #expect(PlanReading.latest(from: Data("{}".utf8)) == nil)
}
