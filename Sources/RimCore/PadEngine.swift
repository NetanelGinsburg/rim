import CoreGraphics
import Foundation

/// How far the finger moves for one step, compared to what the control asks for.
public enum SlideSpeed: String, CaseIterable, Sendable {
    case slow, normal, fast

    public var stretch: Double {
        switch self {
        case .slow: 1.5
        case .normal: 1
        case .fast: 0.65
        }
    }
}

public enum PadZone: Equatable, Sendable { case left, right, top, bottom, middle }

/// Follows one finger while the key is held and decides what happens.
/// Runs on the trackpad's thread, so vibrations stay in step with the finger.
public final class PadEngine: @unchecked Sendable {
    public struct Snapshot: Equatable, Sendable {
        public var pad: Pad
        public var isHeld = false
        public var zone: PadZone?
        /// Steps moved along an edge since the finger landed. Down and left are negative.
        public var steps = 0
        public var isForward = true
        public var button: Int?
        public var ranButton: Int?
        /// The line being drawn in the middle, in millimetres from the bottom left.
        public var stroke: [CGPoint] = []
        public var drawing: Drawing?
    }

    /// How the last drawing ended.
    public enum Drawing: Equatable, Sendable {
        case ran(DrawnShape)
        case unknown
    }

    public enum Output: Equatable, Sendable {
        case tick(Waveform)
        case bump
        case run(Action)
        case appStep(Int)
        case chooseApp
        case cancelApp
        /// While a new shape is being taught.
        case drew([CGPoint])
    }

    public static let edgeRange = 8.0...18.0 // millimetres
    public static let standardEdge = 12.0
    public static let appSpacing = 9.0
    /// Until a finger has moved this far, it may still be a tap or a click.
    static let drawingStart = 3.0
    static let drawingSpacing = 7.0

    private let surface: CGSize
    private let play: @Sendable (Output) -> Void
    private let lock = NSLock()
    private var state: Snapshot
    private var nextPad: Pad
    private var edge = PadEngine.standardEdge
    private var stretch = SlideSpeed.normal.stretch
    private var fingerID: Int32?
    private var anchor = 0.0 // millimetres along the edge
    /// A finger already down, or one that turned into a scroll, is the Mac's until it lifts.
    private var ignoring = false
    private var shapes: [DrawnShape] = []
    private var isTeaching = false
    private var path: [CGPoint] = []
    private var sinceTick = 0.0

    public init(surface: CGSize, pad: Pad, play: @escaping @Sendable (Output) -> Void) {
        self.surface = surface
        self.play = play
        nextPad = pad
        state = Snapshot(pad: pad)
    }

    /// True while a finger on an edge should keep the pointer still.
    public var ownsFinger: Bool {
        lock.withLock { state.isHeld && state.zone != nil && (state.zone != .middle || !state.stroke.isEmpty) }
    }

    public var snapshot: Snapshot { lock.withLock { state } }

    public func setEdge(_ millimetres: Double) { lock.withLock { edge = millimetres } }

    public func setSpeed(_ speed: SlideSpeed) { lock.withLock { stretch = speed.stretch } }

    /// While teaching, drawings are passed on instead of recognized.
    public func use(_ shapes: [DrawnShape], isTeaching: Bool = false) {
        lock.withLock {
            self.shapes = shapes.filter(\.isOn)
            self.isTeaching = isTeaching
        }
    }

    /// A pressed trackpad is a click or a drag, not a drawing.
    public func click() {
        lock.withLock { if state.zone == .middle, state.stroke.isEmpty { giveUp() } }
    }

    /// Takes effect with the next finger, never in the middle of a slide.
    public func use(_ pad: Pad) -> Snapshot {
        lock.withLock {
            nextPad = pad
            if state.zone == nil { state.pad = pad }
            return state
        }
    }

    public func setHeld(_ held: Bool) -> Snapshot {
        lock.withLock {
            guard held != state.isHeld else { return state }
            if !held, isSwitchingApps { play(.cancelApp) }
            state = Snapshot(pad: nextPad, isHeld: held)
            ignoring = fingerID != nil
            return state
        }
    }

    public func receive(_ touches: [Touch]) -> Snapshot {
        lock.lock()
        defer { lock.unlock() }

        guard !touches.isEmpty else {
            lift()
            fingerID = nil
            ignoring = false
            return state
        }
        guard state.isHeld else {
            fingerID = touches[0].id
            return state
        }
        guard !ignoring else { return state }

        if let fingerID, let touch = touches.first(where: { $0.id == fingerID }) {
            if touches.count > 1, !hasActed {
                giveUp()
            } else {
                move(touch)
            }
        } else if touches.count == 1, fingerID == nil {
            land(touches[0])
        } else {
            giveUp()
        }
        return state
    }

    // MARK: -

    private var isSwitchingApps: Bool {
        guard let zone = state.zone, let control = control(at: zone) else { return false }
        return control == .apps
    }

    private var hasActed: Bool { state.steps != 0 }

    private func giveUp() {
        if isSwitchingApps { play(.cancelApp) }
        ignoring = true
        state.zone = nil
        state.button = nil
        state.steps = 0
        state.stroke = []
    }

    private func land(_ touch: Touch) {
        fingerID = touch.id
        state.pad = nextPad
        state.ranButton = nil
        state.steps = 0
        state.stroke = []
        state.drawing = nil
        let zone = zone(of: touch)
        path = [place(of: touch)]
        sinceTick = 0
        state.zone = zone
        anchor = position(of: touch, in: zone)
        if zone == .top { move(touch, isLanding: true) }
        if isSwitchingApps { play(.appStep(0)) }
    }

    private func move(_ touch: Touch, isLanding: Bool = false) {
        guard let zone = state.zone else { return }
        switch zone {
        case .middle: if !shapes.isEmpty || isTeaching { draw(to: place(of: touch)) }
        case .top:
            // Sliding well below the row lets go of the button without running it.
            let isOnRow = (1 - touch.y) * surface.height < edge * 2
            let count = state.pad.buttons.count
            let button = isOnRow && count > 0 ? min(count - 1, max(0, Int(touch.x * Double(count)))) : nil
            // One firm hit for a tap, softer ones while sliding to another button. Lifting adds none.
            if button != state.button, button != nil { play(.tick(isLanding ? .six : .four)) }
            state.button = button
        case .left, .right, .bottom:
            guard let control = control(at: zone) else { return }
            slide(control, to: position(of: touch, in: zone))
        }
    }

    private func draw(to point: CGPoint) {
        guard let last = path.last, let first = path.first else { return }
        let length = hypot(point.x - last.x, point.y - last.y)
        guard length >= 0.5 else { return }
        path.append(point)
        if state.stroke.isEmpty, hypot(point.x - first.x, point.y - first.y) < Self.drawingStart { return }
        state.stroke = path
        sinceTick += length
        if sinceTick >= Self.drawingSpacing {
            sinceTick = 0
            play(.tick(.three))
        }
    }

    private func finishDrawing() {
        guard ShapeMatcher.size(of: state.stroke) >= ShapeMatcher.smallest else { return }
        if isTeaching {
            play(.bump)
            play(.drew(state.stroke))
        } else if let shape = ShapeMatcher.match(state.stroke, among: shapes) {
            state.drawing = .ran(shape)
            play(.bump)
            play(.run(shape.command.action))
        } else {
            state.drawing = .unknown
        }
    }

    private func slide(_ control: EdgeControl, to position: Double) {
        let asked = switch control {
        case .steps(let step): step.spacing
        case .apps: Self.appSpacing
        case .off: Double.infinity
        }
        let spacing = asked * stretch
        // A fast slide can cross several steps between two readings.
        while abs(position - anchor) >= spacing {
            let isForward = position > anchor
            anchor += isForward ? spacing : -spacing
            state.steps += isForward ? 1 : -1
            state.isForward = isForward
            play(.tick(strength(after: abs(state.steps))))
            switch control {
            case .steps(let step): play(.run((isForward ? step.forward : step.back).action))
            case .apps: play(.appStep(isForward ? 1 : -1))
            case .off: break
            }
        }
    }

    /// The further from where the finger landed, the firmer the tick.
    private func strength(after steps: Int) -> Waveform {
        steps <= 3 ? .three : steps <= 7 ? .four : .six
    }

    private func lift() {
        if state.zone == .top, let button = state.button {
            state.ranButton = button
            play(.run(state.pad.buttons[button].action))
        } else if isSwitchingApps {
            if hasActed { play(.bump) }
            play(hasActed ? .chooseApp : .cancelApp)
        } else if state.zone == .middle, !state.stroke.isEmpty {
            finishDrawing()
        }
        state.zone = nil
        state.button = nil
        state.steps = 0
        state.stroke = []
    }

    /// Edges with nothing on them stay a normal trackpad.
    private func zone(of touch: Touch) -> PadZone {
        let x = touch.x * surface.width, y = touch.y * surface.height
        let zone: PadZone = if y > surface.height - edge { .top }
            else if x < edge { .left }
            else if x > surface.width - edge { .right }
            else if y < edge { .bottom }
            else { .middle }
        let isEmpty = zone == .top ? state.pad.buttons.isEmpty : control(at: zone) == .off
        return isEmpty ? .middle : zone
    }

    private func place(of touch: Touch) -> CGPoint { CGPoint(x: touch.x * surface.width, y: touch.y * surface.height) }

    private func position(of touch: Touch, in zone: PadZone) -> Double {
        zone == .bottom ? touch.x * surface.width : touch.y * surface.height
    }

    private func control(at zone: PadZone) -> EdgeControl? {
        switch zone {
        case .left: state.pad.left
        case .right: state.pad.right
        case .bottom: state.pad.bottom
        case .top, .middle: nil
        }
    }
}
