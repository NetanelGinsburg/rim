import Foundation
import Testing
@testable import RimCore

@Test func `Rim looks for a new version once a week`() {
    let last = Date(timeIntervalSince1970: 1_800_000_000)
    #expect(!UpdateSchedule.isDue(lastCheck: last, now: last))
    #expect(!UpdateSchedule.isDue(lastCheck: last, now: last + UpdateSchedule.week - 1))
    #expect(UpdateSchedule.isDue(lastCheck: last, now: last + UpdateSchedule.week))
}

@Test func `a clock that was set back does not stop the checks`() {
    let last = Date(timeIntervalSince1970: 1_800_000_000)
    #expect(UpdateSchedule.isDue(lastCheck: last, now: last - 60))
}
