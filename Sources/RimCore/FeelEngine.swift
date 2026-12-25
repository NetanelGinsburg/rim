import CoreGraphics
import Foundation

/// The parts of the trackpad, as fractions of its size.
public struct PadLayout: Sendable {
    public static let edge = 12.0 // millimetres

    public let sideWidth: Double
    public let topHeight: Double
    public let buttonCount: Int

    public init(surface: CGSize, buttonCount: Int) {
        sideWidth = Self.edge / surface.width
        topHeight = Self.edge / surface.height
        self.buttonCount = buttonCount
    }

    public enum Zone: Equatable, Sendable { case top, right, middle }

    public func zone(of touch: Touch) -> Zone {
        if touch.y > 1 - topHeight { return .top }
        return touch.x > 1 - sideWidth ? .right : .middle
    }

    public func button(at x: Double) -> Int {
        min(buttonCount - 1, max(0, Int(x * Double(buttonCount))))
    }
}

/// Follows one finger while the key is held and fires the matching vibrations.
public final class FeelEngine: @unchecked Sendable {
    public struct Snapshot: Equatable, Sendable {
        public var level = 0.5
        public var finger: Touch?
        public var zone: PadLayout.Zone?
        public var button: Int?
        public var chosenButton: Int?
        public init() {}
    }

    public let layout: PadLayout
    private let lock = NSLock()
    private let play: @Sendable (Output) -> Void
    private var tracker = SliderTracker()
    private var feel = Feel.rising
    private var active = false
    private var state = Snapshot()

    public enum Output: Equatable, Sendable { case tick(Waveform), bump }

    public init(layout: PadLayout, play: @escaping @Sendable (Output) -> Void) {
        self.layout = layout
        self.play = play
    }

    public func configure(feel: Feel, steps: Int) {
        lock.withLock {
            self.feel = feel
            if tracker.steps != steps { tracker.steps = steps }
        }
    }

    @discardableResult
    public func setActive(_ value: Bool) -> Snapshot {
        lock.withLock {
            active = value
            tracker.end()
            state.zone = nil
            state.button = nil
            state.chosenButton = nil
            return state
        }
    }

    /// Returns what to draw. Vibrations go out before this returns.
    public func receive(_ touches: [Touch]) -> Snapshot {
        lock.lock()
        defer { lock.unlock() }

        // Stay with the finger that started; later fingers and palms are ignored.
        let touch = touches.first { $0.id == state.finger?.id } ?? touches.first
        let isNew = touch?.id != state.finger?.id
        let previousButton = state.button
        state.finger = touch

        guard active else { return state }
        guard let touch else {
            if let previousButton {
                state.chosenButton = previousButton
                play(.bump)
            }
            state.zone = nil
            state.button = nil
            tracker.end()
            return state
        }

        // The part where a finger lands keeps it, even if it wanders out.
        if isNew || state.zone == nil {
            state.zone = layout.zone(of: touch)
            state.button = nil
            state.chosenButton = nil
            tracker.end()
            tracker.begin(at: touch.y)
        }

        switch state.zone {
        case .right:
            switch tracker.move(to: touch.y) {
            case .tick(let level): play(.tick(feel.tick(level: level)))
            case .limit: play(.bump)
            case nil: break
            }
            state.level = tracker.level
        case .top:
            // Sliding well below the row lets go of the button without running it.
            let button = touch.y > 1 - layout.topHeight * 2 ? layout.button(at: touch.x) : nil
            if let button, button != state.button { play(.tick(.four)) }
            state.button = button
        case .middle, nil: break
        }
        return state
    }
}
