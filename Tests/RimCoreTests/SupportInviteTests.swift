import Foundation
import Testing
@testable import RimCore

struct SupportInviteTests {
    private let calendar = Calendar(identifier: .gregorian)

    private func day(_ year: Int, _ month: Int, _ day: Int) throws -> Date {
        try #require(calendar.date(from: DateComponents(year: year, month: month, day: day)))
    }

    @Test func firstWaitsThreeMonths() throws {
        let first = try day(2026, 12, 25)
        #expect(!SupportInvite.isDue(firstUse: first, lastAsked: nil, now: first, calendar: calendar))
        #expect(!SupportInvite.isDue(firstUse: first, lastAsked: nil, now: try day(2027, 3, 24), calendar: calendar))
        #expect(SupportInvite.isDue(firstUse: first, lastAsked: nil, now: try day(2027, 3, 25), calendar: calendar))
    }

    @Test func thenWaitsSixMonthsFromTheLastTime() throws {
        let first = try day(2026, 12, 25), asked = try day(2027, 5, 10)
        #expect(!SupportInvite.isDue(firstUse: first, lastAsked: asked, now: try day(2027, 11, 9), calendar: calendar))
        #expect(SupportInvite.isDue(firstUse: first, lastAsked: asked, now: try day(2027, 11, 10), calendar: calendar))
    }

    @Test func aClockSetBackIsNotDue() throws {
        #expect(!SupportInvite.isDue(firstUse: try day(2027, 1, 1), lastAsked: nil, now: try day(2026, 1, 1), calendar: calendar))
    }
}
