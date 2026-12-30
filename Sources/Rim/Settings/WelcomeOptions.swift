import RimCore
import SwiftUI

/// A few settings to turn on or off, with a small Mac that shows what each one does.
struct OptionsStep: View {
    let controller: Controller
    /// The option the user touched last. Until then each one gets its turn.
    @State var chosen: Option?
    @State private var strength = HapticStrength.strong

    enum Option: CaseIterable {
        case edges, notch, shapes, vibration

        var title: String {
            switch self {
            case .edges: "Labels at the screen's edges"
            case .notch: "Controls under the notch"
            case .shapes: "Draw shapes"
            case .vibration: "Vibration"
            }
        }

        var text: String {
            switch self {
            case .edges: "See what every slide does while you hold the key."
            case .notch: "What you're doing drops down from the top."
            case .shapes: "Draw in the middle, like a square for a screenshot."
            case .vibration: "Feel a tick for every step."
            }
        }

        fileprivate var move: DemoMove {
            switch self {
            case .edges, .vibration: .slide(.right)
            case .notch: .slide(.bottom)
            case .shapes: .square
            }
        }
    }

    var body: some View {
        VStack(spacing: 26) {
            VStack(spacing: 6) {
                Text("Make it yours").font(.system(size: 34, weight: .bold))
                Text("Turn on what you like.").font(.title3).foregroundStyle(.secondary)
            }
            DemoClock { time in
                let shown = chosen ?? Option.allCases[Int(time / DemoMove.seconds) % Option.allCases.count]
                HStack(alignment: .center, spacing: 32) {
                    demo(shown, time).frame(width: 330)
                    VStack(spacing: 4) {
                        ForEach(Option.allCases, id: \.self) { row($0, isShown: $0 == shown) }
                    }
                }
            }
            Text("There are more options in Rim's settings, such as slide speed and apps to leave alone.").foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .onAppear { if controller.preferences.haptics != .off { strength = controller.preferences.haptics } }
    }

    private func row(_ option: Option, isShown: Bool) -> some View {
        Toggle(isOn: isOn(option)) {
            SettingLabel(option.title, option.text)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .toggleStyle(.switch)
        .padding(.horizontal, 14)
        .padding(.vertical, 11)
        // The one the picture is about.
        .background(.primary.opacity(isShown ? 0.07 : 0), in: .rect(cornerRadius: 10, style: .continuous))
        .animation(.easeOut(duration: 0.2), value: isShown)
    }

    private func isOn(_ option: Option) -> Binding<Bool> {
        let preferences = controller.preferences
        return Binding {
            switch option {
            case .edges: preferences.showsEdges
            case .notch: preferences.showsNotch
            case .shapes: preferences.drawsShapes
            case .vibration: preferences.haptics != .off
            }
        } set: { on in
            chosen = option
            switch option {
            case .edges: preferences.showsEdges = on
            case .notch: preferences.showsNotch = on
            case .shapes: preferences.drawsShapes = on
            case .vibration:
                preferences.haptics = on ? strength : .off
                if on { Haptics.shared.bump() }
            }
        }
    }

    /// Before the user has touched anything, an option is shown as if it's on, so they can see what they would get.
    private func shows(_ option: Option, _ shown: Option) -> Bool { isOn(option).wrappedValue || (chosen == nil && option == shown) }

    private func demo(_ option: Option, _ time: Double) -> some View {
        let edge = controller.edgeShare
        var frame = option.move.frame(at: time, edge: edge)
        if option == .shapes, !shows(.shapes, option) {
            frame.trail = []
            frame.amount = 0
        }
        let before = option.move.frame(at: max(0, time - 0.05), edge: edge)
        let isSliding = frame.isTouching && option != .shapes
        let isForward = isSliding && frame.amount > 0.03 ? frame.amount >= before.amount : nil
        let zone: PadZone? = !isSliding ? nil : option == .notch ? .bottom : .right
        return VStack(spacing: 18) {
            DemoScreen(move: option.move, amount: frame.amount)
                .overlay {
                    EdgeLabelsView(pad: .everyday, zone: zone, isForward: isForward, isShown: shows(.edges, option) && frame.isHeld && option != .shapes, scale: 0.6)
                }
                .overlay(alignment: .top) { MiniNotch(control: isSliding && shows(.notch, option) ? (zone == .bottom ? Pad.everyday.bottom : Pad.everyday.right) : nil, isForward: isForward ?? true) }
                .clipShape(.rect(cornerRadius: 10, style: .continuous))
                .aspectRatio(1.6, contentMode: .fit)
            PadStage(controller: controller, pad: .everyday, demo: frame, isCompact: true)
                .overlay { if isSliding, shows(.vibration, option), let finger = frame.finger { Ripples(place: finger, time: time) } }
                .frame(width: 240)
        }
        .accessibilityElement()
        .accessibilityLabel("\(option.title). \(option.text)")
    }
}

/// The display under the notch, on the small Mac.
private struct MiniNotch: View {
    let control: EdgeControl?
    let isForward: Bool

    var body: some View {
        let isOpen = control != nil
        ZStack(alignment: .bottom) {
            UnevenRoundedRectangle(bottomLeadingRadius: isOpen ? 11 : 5, bottomTrailingRadius: isOpen ? 11 : 5, style: .continuous).fill(.black)
            if case .steps(let steps) = control {
                let way = isForward ? steps.forward : steps.back
                Label(way.title, systemImage: way.symbol)
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.white)
                    .padding(.bottom, 8)
                    .transition(.opacity)
            }
        }
        .frame(width: isOpen ? 132 : 62, height: isOpen ? 40 : 12)
        .animation(.spring(duration: 0.26, bounce: 0.12), value: isOpen)
    }
}

/// A tick you can see: rings leave the finger.
private struct Ripples: View {
    let place: CGPoint
    let time: Double
    /// The rings may leave the trackpad.
    private let room = 40.0

    var body: some View {
        Canvas { context, size in
            let middle = CGPoint(x: room + place.x * (size.width - room * 2), y: room + (1 - place.y) * (size.height - room * 2))
            for offset in [0.0, 0.5] {
                let part = (time / 0.6 + offset).truncatingRemainder(dividingBy: 1)
                let radius = 12 + 22 * part
                context.stroke(
                    Path(ellipseIn: CGRect(x: middle.x - radius, y: middle.y - radius, width: radius * 2, height: radius * 2)),
                    with: .color(.rim.opacity(1 - part)), lineWidth: 2)
            }
        }
        .padding(-room)
        .allowsHitTesting(false)
    }
}
