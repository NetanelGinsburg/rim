import Foundation

/// Turns a finger's movement along an edge into a level and the moments to vibrate.
///
/// Movement is relative: the level carries on from where it was, so touching the edge
/// never makes it jump, and turning back at 0% or 100% answers at once.
public struct SliderTracker: Sendable {
    public enum Event: Equatable, Sendable {
        case tick(level: Double)
        case limit
    }

    public private(set) var level: Double
    /// Ticks from 0% to 100%.
    public var steps: Int {
        didSet { notch = (level * Double(steps)).rounded() }
    }
    /// How much of the edge's length covers 0% to 100%.
    public var travel: Double

    private var lastPosition: Double?
    private var notch: Double
    private var atLimit: Bool

    public init(level: Double = 0.5, steps: Int = 20, travel: Double = 0.8) {
        self.level = level
        self.steps = steps
        self.travel = travel
        notch = (level * Double(steps)).rounded()
        atLimit = level <= 0 || level >= 1
    }

    public mutating func begin(at position: Double) {
        lastPosition = position
    }

    public mutating func end() {
        lastPosition = nil
    }

    public mutating func move(to position: Double) -> Event? {
        guard let last = lastPosition else {
            begin(at: position)
            return nil
        }
        lastPosition = position
        level = min(1, max(0, level + (position - last) / travel))

        if level == 0 || level == 1 {
            notch = level * Double(steps)
            defer { atLimit = true }
            return atLimit ? nil : .limit
        }
        // Leave the end properly before it can bump again.
        if level > 0.02 && level < 0.98 { atLimit = false }

        // 0.6, not 0.5: a finger resting between two notches must not chatter.
        let exact = level * Double(steps)
        guard abs(exact - notch) > 0.6 else { return nil }
        notch = exact.rounded()
        return notch == 0 || notch == Double(steps) ? nil : .tick(level: level)
    }
}
