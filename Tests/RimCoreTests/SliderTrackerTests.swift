import Testing
@testable import RimCore

private func slide(_ tracker: inout SliderTracker, from: Double, to: Double, frames: Int = 200) -> [SliderTracker.Event] {
    tracker.begin(at: from)
    defer { tracker.end() }
    return (1...frames).compactMap { tracker.move(to: from + (to - from) * Double($0) / Double(frames)) }
}

@Test func `landing on the edge does not change the level`() {
    var tracker = SliderTracker(level: 0.3)
    tracker.begin(at: 0.9)
    #expect(tracker.move(to: 0.9) == nil)
    #expect(tracker.level == 0.3)
}

@Test(arguments: [10, 20, 40]) func `a full slide ticks once per step and bumps once`(steps: Int) {
    var tracker = SliderTracker(level: 0, steps: steps, travel: 0.8)
    let events = slide(&tracker, from: 0.1, to: 0.95, frames: 400)
    #expect(events.filter { $0 == .limit }.count == 1)
    #expect(events.last == .limit)
    #expect(events.count - 1 == steps - 1)
    #expect(tracker.level == 1)
}

@Test func `a trembling finger does not chatter`() {
    var tracker = SliderTracker(level: 0.525, steps: 20, travel: 0.8)
    tracker.begin(at: 0.5)
    let events = (0..<100).compactMap { tracker.move(to: 0.5 + ($0.isMultiple(of: 2) ? 0.002 : -0.002)) }
    #expect(events.count <= 1)
}

@Test func `turning back at the top answers at once`() {
    var tracker = SliderTracker(level: 0.95, steps: 20, travel: 0.8)
    _ = slide(&tracker, from: 0.2, to: 0.9)
    #expect(tracker.level == 1)
    _ = slide(&tracker, from: 0.9, to: 0.82)
    #expect(abs(tracker.level - 0.9) < 0.001)
}

@Test func `ticks get stronger as the level rises`() {
    #expect([0.1, 0.5, 0.9].map(Feel.rising.tick) == [.three, .four, .six])
}
