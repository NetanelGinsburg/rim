import RimCore
import SwiftUI

// A finger that shows by itself how Rim works. The rainbow stays with the AI, so everything here uses the accent color.

/// One moment of such a demonstration.
struct DemoFrame: Equatable {
    var isHeld = false
    /// From the bottom left, 0 to 1.
    var finger: CGPoint?
    var isTouching = false
    /// What is under the finger.
    var part: PadPart?
    /// How far the result has come, 0 to 1.
    var amount = 0.0
    var trail: [CGPoint] = []
}

/// Hold the key, do one thing, let go.
enum DemoMove: Hashable {
    case hold, slide(PadPart), tap(Int, of: Int), square

    static let seconds = 3.6

    /// - Parameter edge: the width of the edges as a part of the trackpad's width and height.
    func frame(at time: Double, edge: CGSize) -> DemoFrame {
        let time = time.truncatingRemainder(dividingBy: Self.seconds)
        var frame = DemoFrame(isHeld: (0.3..<3.2).contains(time))
        guard self != .hold else { return frame }
        let part = Self.part(time, 0.9, 2.7)
        let isNear = (0.6..<3.0).contains(time)
        frame.isTouching = (0.9..<2.7).contains(time)
        var finger: CGPoint
        switch self {
        case .hold: return frame
        case .slide(let side):
            // There, and a little way back: sliding back takes it back.
            let place = 0.2 + 0.62 * Self.ease(min(part / 0.62, 1)) - 0.24 * Self.ease(max(0, (part - 0.72) / 0.28))
            finger = switch side {
            case .left: CGPoint(x: edge.width / 2, y: place)
            case .right: CGPoint(x: 1 - edge.width / 2, y: place)
            default: CGPoint(x: place, y: edge.height / 2)
            }
            frame.amount = (place - 0.2) / 0.62
            if frame.isTouching { frame.part = side }
        case .tap(let index, let count):
            finger = CGPoint(x: (Double(index) + 0.5) / Double(count), y: 1 - edge.height / 2)
            frame.isTouching = (1.1..<1.5).contains(time)
            // It runs when the finger lifts.
            frame.amount = Self.ease(Self.part(time, 1.5, 1.9))
            if frame.isTouching { frame.part = .button(index) }
        case .square:
            let corners = [CGPoint(x: 0.36, y: 0.72), CGPoint(x: 0.64, y: 0.72), CGPoint(x: 0.64, y: 0.34), CGPoint(x: 0.36, y: 0.34), CGPoint(x: 0.36, y: 0.72)]
            let way = Self.ease(Self.part(time, 0.9, 2.1)) * 4, side = min(Int(way), 3), rest = way - Double(side)
            finger = CGPoint(
                x: corners[side].x + (corners[side + 1].x - corners[side].x) * rest, y: corners[side].y + (corners[side + 1].y - corners[side].y) * rest)
            frame.isTouching = (0.9..<2.15).contains(time)
            if frame.isTouching { frame.trail = Array(corners[0...side]) + [finger] }
            frame.amount = Self.ease(Self.part(time, 2.2, 2.6))
        }
        if isNear { frame.finger = finger }
        return frame
    }

    private static func part(_ time: Double, _ start: Double, _ end: Double) -> Double { min(max((time - start) / (end - start), 0), 1) }

    /// Slow at both ends, as a hand is.
    static func ease(_ x: Double) -> Double { x < 0.5 ? 4 * x * x * x : 1 - pow(-2 * x + 2, 3) / 2 }
}

/// Seconds since it appeared. With less motion it stands still at a moment that explains the most.
struct DemoClock<Content: View>: View {
    var still = 1.9
    @ViewBuilder let content: (Double) -> Content
    @State private var start = Date()
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 60, paused: reduceMotion)) { time in
            content(reduceMotion ? still : max(0, time.date.timeIntervalSince(start)))
        }
    }
}

/// The trackpad with its rim lighting up while the key is held, by the finger of the user or of a demonstration.
struct PadStage: View {
    let controller: Controller
    let pad: Pad
    var demo: DemoFrame?
    var isCompact = false

    private var isHeld: Bool { demo?.isHeld ?? controller.live.isHeld }
    private let corners = RoundedRectangle(cornerRadius: 14, style: .continuous)

    var body: some View {
        TrackpadDrawing(controller: controller, pad: pad, isCompact: isCompact, demo: demo)
            .overlay { GeometryReader { line($0.size) }.allowsHitTesting(false) }
            .overlay { corners.strokeBorder(Color.rim, lineWidth: 3).opacity(isHeld ? 1 : 0) }
            .background { corners.fill(Color.rim).blur(radius: 22).opacity(isHeld ? 0.45 : 0) }
            .animation(.easeOut(duration: 0.18), value: isHeld)
            .allowsHitTesting(false)
    }

    /// What is being drawn in the middle.
    private func line(_ size: CGSize) -> some View {
        let surface = Trackpad.shared.surface
        let points = demo?.trail ?? controller.live.stroke.map { CGPoint(x: $0.x / surface.width, y: $0.y / surface.height) }
        return Path { $0.addLines(points.map { CGPoint(x: $0.x * size.width, y: (1 - $0.y) * size.height) }) }
            .stroke(Color.rim, style: .init(lineWidth: 5, lineCap: .round, lineJoin: .round))
    }
}

extension Controller {
    /// The edges as a part of the trackpad.
    var edgeShare: CGSize { CGSize(width: preferences.edge / Trackpad.shared.surface.width, height: preferences.edge / Trackpad.shared.surface.height) }
}

/// Four things Rim can do, one after the other: the trackpad on the left, what happens on the screen on the right.
struct RimDemo: View {
    let controller: Controller
    let time: Double

    private struct Scene {
        let move: DemoMove, title: String, result: String
    }

    private static let scenes = [
        Scene(move: .slide(.bottom), title: "Slide along the bottom", result: "and move through a video"),
        Scene(move: .slide(.right), title: "Slide up the side", result: "and zoom in"),
        Scene(move: .tap(2, of: 4), title: "Tap a button on top", result: "and the window moves over"),
        Scene(move: .square, title: "Draw a square", result: "and take a screenshot"),
    ]
    static let seconds = DemoMove.seconds * Double(scenes.count)

    var body: some View {
        let index = Int(time / DemoMove.seconds) % Self.scenes.count, scene = Self.scenes[index]
        let frame = scene.move.frame(at: time, edge: controller.edgeShare)
        VStack(spacing: 22) {
            HStack(spacing: 28) {
                PadStage(controller: controller, pad: .everyday, demo: frame, isCompact: true)
                DemoScreen(move: scene.move, amount: frame.amount)
                    .aspectRatio(Trackpad.shared.surface.width / Trackpad.shared.surface.height, contentMode: .fit)
            }
            HStack(spacing: 14) {
                KeyRow(key: controller.preferences.holdKey, isHeld: frame.isHeld)
                (Text(scene.title).fontWeight(.semibold) + Text(" \(scene.result)").foregroundStyle(.secondary))
                    .font(.title3)
                    .id(index)
                    .transition(.opacity)
            }
            .animation(.easeOut(duration: 0.2), value: index)
        }
        .accessibilityElement()
        .accessibilityLabel("Hold a key. " + Self.scenes.map { "\($0.title) \($0.result)." }.joined(separator: " "))
    }
}

/// A small screen with a landscape: a film whose sun moves, a picture to zoom into, a window, a screenshot.
struct DemoScreen: View {
    let move: DemoMove
    let amount: Double

    var body: some View {
        GeometryReader { geometry in
            let size = geometry.size
            ZStack(alignment: .topLeading) {
                Color(nsColor: .underPageBackgroundColor)
                switch move {
                case .slide(.bottom):
                    Landscape(day: amount)
                    player(size)
                case .slide: Landscape(day: 0.3).scaleEffect(1 + amount * 2.4, anchor: UnitPoint(x: 0.34, y: 0.56))
                case .tap: window(size)
                case .square, .hold:
                    Landscape(day: 0.75)
                    Color.white.opacity(amount > 0 ? 0.8 * (1 - amount) : 0)
                    Landscape(day: 0.75)
                        .frame(width: size.width * 0.3, height: size.height * 0.3)
                        .clipShape(.rect(cornerRadius: 5))
                        .overlay { RoundedRectangle(cornerRadius: 5).strokeBorder(.white, lineWidth: 2) }
                        .shadow(color: .black.opacity(0.35), radius: 6, y: 2)
                        .offset(x: size.width * 0.66 + (1 - amount) * 24, y: size.height * 0.64)
                        .opacity(amount)
                }
            }
        }
        .clipShape(.rect(cornerRadius: 10, style: .continuous))
        .overlay { RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Color(nsColor: .tertiaryLabelColor)) }
    }

    private func player(_ size: CGSize) -> some View {
        ZStack(alignment: .leading) {
            Capsule().fill(.white.opacity(0.4)).frame(height: 5)
            Capsule().fill(.white).frame(width: max(5, (size.width - 32) * amount), height: 5)
            Circle().fill(.white).frame(width: 13, height: 13).offset(x: (size.width - 32) * amount - 6)
        }
        .shadow(color: .black.opacity(0.3), radius: 3)
        .frame(width: size.width - 32)
        .offset(x: 16, y: size.height - 26)
    }

    private func window(_ size: CGSize) -> some View {
        // From somewhere in the middle to exactly the left half.
        let small = CGRect(x: size.width * 0.27, y: size.height * 0.2, width: size.width * 0.52, height: size.height * 0.56)
        let half = CGRect(x: 0, y: 0, width: size.width / 2, height: size.height)
        func mix(_ from: CGFloat, _ to: CGFloat) -> CGFloat { from + (to - from) * amount }
        return ZStack(alignment: .topLeading) {
            Landscape(day: 0.5).opacity(0.55)
            VStack(alignment: .leading, spacing: 9) {
                HStack(spacing: 5) { ForEach(0..<3, id: \.self) { _ in Circle().fill(.tertiary).frame(width: 7, height: 7) } }
                ForEach([0.85, 0.6, 0.75], id: \.self) { part in
                    Capsule().fill(.quaternary).frame(width: mix(small.width, half.width) * part - 20, height: 6)
                }
                Spacer(minLength: 0)
            }
            .padding(10)
            .frame(width: mix(small.width, half.width), height: mix(small.height, half.height), alignment: .topLeading)
            .background(Color(nsColor: .windowBackgroundColor), in: .rect(cornerRadius: 8 * (1 - amount)))
            .shadow(color: .black.opacity(0.3), radius: 8, y: 3)
            .offset(x: mix(small.minX, half.minX), y: mix(small.minY, half.minY))
        }
    }
}

/// Hills under a sky, from morning (0) to evening (1).
private struct Landscape: View {
    let day: Double

    var body: some View {
        Canvas { context, size in
            func mix(_ stops: [(Double, Double, Double)]) -> Color {
                let place = min(max(day, 0), 1) * Double(stops.count - 1), index = min(Int(place), stops.count - 2), part = place - Double(index)
                let from = stops[index], to = stops[index + 1]
                return Color(red: from.0 + (to.0 - from.0) * part, green: from.1 + (to.1 - from.1) * part, blue: from.2 + (to.2 - from.2) * part)
            }
            let all = CGRect(origin: .zero, size: size)
            context.fill(Path(all), with: .linearGradient(
                Gradient(colors: [mix([(0.50, 0.66, 0.84), (0.33, 0.64, 0.90), (0.17, 0.19, 0.40)]), mix([(0.98, 0.83, 0.67), (0.77, 0.90, 0.97), (0.93, 0.50, 0.36)])]),
                startPoint: .zero, endPoint: CGPoint(x: 0, y: size.height * 0.8)))
            let sun = CGPoint(x: size.width * (0.12 + 0.76 * day), y: size.height * (0.62 - 0.46 * sin(.pi * day)))
            let radius = size.height * 0.09
            context.fill(Path(ellipseIn: CGRect(x: sun.x - radius, y: sun.y - radius, width: radius * 2, height: radius * 2)), with: .color(mix([(1, 0.93, 0.78), (1, 0.96, 0.76), (1, 0.80, 0.52)])))
            func hill(_ start: Double, _ top: Double, _ end: Double, _ peak: Double, _ color: Color) {
                context.fill(Path { path in
                    path.move(to: CGPoint(x: 0, y: size.height * start))
                    path.addQuadCurve(to: CGPoint(x: size.width, y: size.height * end), control: CGPoint(x: size.width * peak, y: size.height * top))
                    path.addLine(to: CGPoint(x: size.width, y: size.height))
                    path.addLine(to: CGPoint(x: 0, y: size.height))
                }, with: .color(color))
            }
            hill(0.72, 0.22, 0.80, 0.36, mix([(0.44, 0.58, 0.60), (0.36, 0.62, 0.55), (0.29, 0.27, 0.43)]))
            // Small enough to be worth zooming into.
            let house = CGRect(x: size.width * 0.305, y: size.height * 0.475, width: size.width * 0.07, height: size.height * 0.085)
            context.fill(Path(house), with: .color(mix([(0.96, 0.92, 0.84), (0.98, 0.96, 0.90), (0.52, 0.45, 0.55)])))
            context.fill(Path { path in
                path.addLines([CGPoint(x: house.minX - 3, y: house.minY), CGPoint(x: house.midX, y: house.minY - size.height * 0.06), CGPoint(x: house.maxX + 3, y: house.minY)])
            }, with: .color(mix([(0.72, 0.36, 0.30), (0.78, 0.36, 0.28), (0.36, 0.20, 0.30)])))
            for place in [0.2, 0.58] {
                let window = CGRect(x: house.minX + house.width * place, y: house.minY + house.height * 0.3, width: house.width * 0.22, height: house.height * 0.36)
                context.fill(Path(window), with: .color(mix([(0.42, 0.55, 0.64), (0.40, 0.56, 0.68), (1, 0.82, 0.45)])))
            }
            hill(0.92, 0.52, 0.66, 0.70, mix([(0.29, 0.46, 0.44), (0.22, 0.48, 0.38), (0.17, 0.17, 0.31)]))
        }
    }
}

/// The marks of the edges fly off the rim, once.
struct TickBurst: View {
    let time: Double
    static let seconds = 1.8

    private struct Tick { let place, angle, speed, spin: Double; let isAccent: Bool }
    private static let ticks: [Tick] = {
        var random = SystemRandomNumberGenerator()
        return (0..<90).map { index in
            Tick(place: Double(index) / 90, angle: .random(in: -0.6...0.6, using: &random), speed: .random(in: 120...330, using: &random),
                 spin: .random(in: -5...5, using: &random), isAccent: index % 3 != 0)
        }
    }()
    private let room = 170.0

    var body: some View {
        Canvas { context, size in
            guard time > 0, time < Self.seconds else { return }
            let pad = CGRect(origin: .zero, size: size).insetBy(dx: room, dy: room)
            let rim = Path(roundedRect: pad, cornerRadius: 14)
            let far = 1 - exp(-3 * time)
            for tick in Self.ticks {
                guard let start = rim.trimmedPath(from: 0, to: max(tick.place, 0.001)).currentPoint else { continue }
                let out = atan2((start.y - pad.midY) * pad.width / pad.height, start.x - pad.midX) + tick.angle
                var one = context
                one.translateBy(x: start.x + cos(out) * tick.speed * far * 0.55, y: start.y + sin(out) * tick.speed * far * 0.55 + 90 * time * time)
                one.rotate(by: .radians(out + tick.spin * time))
                one.opacity = 1 - pow(time / Self.seconds, 3)
                one.fill(Path(roundedRect: CGRect(x: -8, y: -1.75, width: 16, height: 3.5), cornerRadius: 1.75), with: tick.isAccent ? .color(.rim) : .color(.secondary))
            }
        }
        .padding(-room)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
