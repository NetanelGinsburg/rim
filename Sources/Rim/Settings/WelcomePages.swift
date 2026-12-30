import AppKit
import RimCore
import SwiftUI

// The pages of the introduction that are there to be played with.

struct HelloStep: View {
    let controller: Controller

    var body: some View {
        VStack(spacing: 34) {
            VStack(spacing: 8) {
                Text("Hello!").font(.system(size: 60, weight: .bold))
                Text("This is Rim. It turns the edges of your trackpad into controls.").font(.title2).foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)
            DemoClock { RimDemo(controller: controller, time: $0) }
        }
        .frame(maxWidth: .infinity)
    }
}

// MARK: - The key

struct KeyStep: View {
    let controller: Controller
    @State private var finder = KeyFinder()
    @State private var hasHeld = false

    private var key: HoldKey { controller.preferences.holdKey }

    var body: some View {
        VStack(spacing: 24) {
            VStack(spacing: 6) {
                Text("Which key do you want to hold?").font(.system(size: 34, weight: .bold))
                Text("Press it on your keyboard, or click it here.").font(.title3).foregroundStyle(.secondary)
            }
            DemoClock(still: 0) { time in
                // Shows the press until the user has done it.
                let demo = hasHeld || finder.down != nil ? nil : DemoMove.hold.frame(at: time, edge: controller.edgeShare)
                let isHeld = demo?.isHeld ?? controller.live.isHeld
                VStack(spacing: 18) {
                    BigKeyboard(key: key, down: finder.down ?? (isHeld ? key : nil)) { controller.preferences.holdKey = $0 }
                    PadStage(controller: controller, pad: controller.store.library.everyday, demo: demo, isCompact: true)
                        .frame(width: 290)
                    Text(isHeld ? "The rim is on" : "Hold \(key.name)").font(.title3.weight(.semibold))
                }
            }
            HStack(spacing: 10) {
                if HoldKey.busy.contains(key) { Text("Rim will also wake when you use this key in a shortcut.").foregroundStyle(.secondary) }
                Menu("Use two keys together") {
                    ForEach(HoldKey.pairs, id: \.self) { pair in Button(pair.name) { controller.preferences.holdKey = pair } }
                }
                .menuStyle(.borderlessButton)
                .fixedSize()
            }
            PermissionNotice(controller: controller)
        }
        .frame(maxWidth: .infinity)
        .onAppear { finder.start { controller.preferences.holdKey = $0 } }
        .onDisappear { finder.stop() }
        .onChange(of: controller.live.isHeld) { _, isHeld in if isHeld { hasHeld = true } }
    }
}

/// Notices which key is pressed and let go by itself, without another key: that's a choice and not a shortcut.
@MainActor @Observable
final class KeyFinder {
    private(set) var down: HoldKey?
    @ObservationIgnored private var candidate: HoldKey?
    @ObservationIgnored private var monitor: Any?

    func start(onChoose: @escaping (HoldKey) -> Void) {
        guard monitor == nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.flagsChanged, .keyDown]) { [weak self] event in
            let flags = event.type == .flagsChanged ? UInt64(event.modifierFlags.rawValue) : nil
            MainActor.assumeIsolated { self?.see(flags, onChoose) }
            return event
        }
    }

    func stop() {
        monitor.map(NSEvent.removeMonitor)
        monitor = nil
        down = nil
        candidate = nil
    }

    private func see(_ flags: UInt64?, _ onChoose: (HoldKey) -> Void) {
        guard let flags else { return candidate = nil }
        let held = (HoldKey.quiet + HoldKey.busy).filter { $0.isHeld(in: flags) }
        switch held.count {
        case 0:
            if let candidate, NSApp.isActive { onChoose(candidate) }
            candidate = nil
        case 1: candidate = down == nil ? held[0] : candidate
        default: candidate = nil
        }
        down = held.count == 1 ? held[0] : nil
    }
}

/// The two lowest rows of a MacBook keyboard, to scale. Keys that can wake Rim stand out and can be clicked.
private struct BigKeyboard: View {
    let key: HoldKey
    let down: HoldKey?
    let choose: (HoldKey) -> Void

    private let unit = 45.0
    private let gap = 5.0

    var body: some View {
        VStack(spacing: gap) {
            HStack(spacing: gap) {
                plain("⇧", 2.25)
                ForEach(["Z", "X", "C", "V", "B", "N", "M", ",", ".", "/"], id: \.self) { plain($0, 1) }
                cap(.rightShift, "⇧", 2.25)
            }
            HStack(spacing: gap) {
                cap(.fn, "fn", 1)
                cap(.leftControl, "⌃", 1)
                cap(.leftOption, "⌥", 1)
                cap(.leftCommand, "⌘", 1.25)
                plain("", 5)
                cap(.rightCommand, "⌘", 1.25)
                cap(.rightOption, "⌥", 1)
                plain("◀", 1)
                VStack(spacing: 2) { plain("▲", 1, height: 21.5); plain("▼", 1, height: 21.5) }
                plain("▶", 1)
            }
        }
        .padding(12)
        .background(.primary.opacity(0.05), in: .rect(cornerRadius: 14, style: .continuous))
    }

    private func width(_ units: Double) -> Double { units * unit + (units - 1) * gap }

    private func plain(_ label: String, _ units: Double, height: Double = 45) -> some View {
        Text(label)
            .font(.system(size: height < 40 ? 8 : 13))
            .foregroundStyle(.tertiary)
            .frame(width: width(units), height: height)
            .background(.primary.opacity(0.04), in: .rect(cornerRadius: height < 40 ? 4 : 7, style: .continuous))
            .accessibilityHidden(true)
    }

    private func cap(_ one: HoldKey, _ label: String, _ units: Double) -> some View {
        let isChosen = isPart(one, of: key), isDown = down.map { isPart(one, of: $0) } ?? false
        return Button { choose(one) } label: {
            Text(label)
                .font(.system(size: 19, weight: .semibold))
                .foregroundStyle(isChosen ? .white : .primary)
                .frame(width: width(units), height: unit)
                .background {
                    let shape = RoundedRectangle(cornerRadius: 7, style: .continuous)
                    // The side of the key, which disappears when it's pressed.
                    shape.fill(.black.opacity(0.3)).offset(y: isDown ? 0 : 2.5)
                    shape.fill(Color(nsColor: .windowBackgroundColor))
                    shape.fill(isChosen ? AnyShapeStyle(Color.rim) : AnyShapeStyle(Color(nsColor: .controlColor)))
                }
                .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .offset(y: isDown ? 2.5 : 0)
        .animation(.easeOut(duration: 0.08), value: isDown)
        .animation(.easeOut(duration: 0.15), value: isChosen)
        .accessibilityLabel(one.name)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }

    private func isPart(_ one: HoldKey, of key: HoldKey) -> Bool {
        switch key {
        case .controlOption: [.leftControl, .leftOption, .rightOption].contains(one)
        case .controlCommand: [.leftControl, .leftCommand, .rightCommand].contains(one)
        case .optionCommand: [.leftOption, .rightOption, .leftCommand, .rightCommand].contains(one)
        default: one == key
        }
    }
}

// MARK: - Trying it

/// One thing to do at a time. A finger shows it until the user does it.
struct TryStep: View {
    let controller: Controller
    @State var done: Set<Int> = []
    @State var shown = 0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private struct Mission { let move: DemoMove, title: String, text: String, short: String }

    private var missions: [Mission] {
        let key = controller.preferences.holdKey.name, buttons = max(pad.buttons.count, 1)
        let all = [
            Mission(move: .hold, title: "Hold \(key)", text: "The rim lights up. Your edges are now controls.", short: "Hold"),
            Mission(move: .slide(.right), title: "Keep holding, and slide along an edge", text: "Feel the ticks? Each one is a step. Slide back to take it back.", short: "Slide"),
            Mission(move: .tap(min(1, buttons - 1), of: buttons), title: "Tap a button on the top edge", text: "It runs when you lift your finger.", short: "Tap"),
            Mission(move: .square, title: "Draw a square in the middle", text: "One line, without lifting. A square takes a screenshot.", short: "Draw"),
        ]
        return controller.preferences.drawsShapes ? all : all.dropLast()
    }

    private var pad: Pad { controller.store.library.everyday }
    private var isFinished: Bool { shown >= missions.count }

    var body: some View {
        VStack(spacing: 20) {
            VStack(spacing: 6) {
                Text(isFinished ? "You've got it!" : missions[shown].title).font(.system(size: 34, weight: .bold))
                Text(isFinished ? "That's all of Rim. Play a bit more, or continue." : missions[shown].text).font(.title3).foregroundStyle(.secondary)
            }
            .multilineTextAlignment(.center)
            .id(shown)
            .transition(reduceMotion ? .opacity : .asymmetric(insertion: .offset(y: 14).combined(with: .opacity), removal: .opacity))
            DemoClock { time in
                let demo = isFinished || done.contains(shown) || controller.live.isHeld ? nil : missions[shown].move.frame(at: time, edge: controller.edgeShare)
                VStack(spacing: 18) {
                    PadStage(controller: controller, pad: pad, demo: demo)
                        .frame(maxWidth: 480)
                        .background { if isFinished { Celebration() } }
                    KeyRow(key: controller.preferences.holdKey, isHeld: demo?.isHeld ?? controller.live.isHeld).scaleEffect(1.2)
                }
            }
            HStack(spacing: 26) {
                ForEach(Array(missions.enumerated()), id: \.offset) { index, mission in
                    HStack(spacing: 7) {
                        Image(systemName: done.contains(index) ? "checkmark.circle.fill" : "\(index + 1).circle")
                            .font(.title2)
                            .contentTransition(.symbolEffect(.replace))
                            .foregroundStyle(done.contains(index) || index == shown ? AnyShapeStyle(Color.rimText) : AnyShapeStyle(.tertiary))
                        Text(mission.short).fontWeight(index == shown ? .semibold : .regular).foregroundStyle(index == shown ? .primary : .secondary)
                    }
                    .accessibilityElement(children: .combine)
                    .accessibilityValue(done.contains(index) ? "Done" : "")
                }
            }
            PermissionNotice(controller: controller)
            Text("Nothing is pressed for real here.").foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .onChange(of: controller.live) { _, live in
            if live.isHeld { finish(0) }
            if live.steps != 0 { finish(1) }
            if live.ranButton != nil { finish(2) }
            if case .ran = live.drawing { finish(3) }
        }
    }

    private func finish(_ index: Int) {
        guard !done.contains(index) else { return }
        withAnimation(.easeOut(duration: 0.2)) { _ = done.insert(index) }
        guard index == shown else { return }
        // Long enough to see the check.
        Task {
            try? await Task.sleep(for: .seconds(0.8))
            withAnimation(.easeOut(duration: 0.25)) { shown = (0..<missions.count).first { !done.contains($0) } ?? missions.count }
        }
    }
}

/// Plays once when it appears.
struct Celebration: View {
    @State private var start = Date()
    @State private var isOver = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        if !reduceMotion, !isOver {
            TimelineView(.animation) { TickBurst(time: $0.date.timeIntervalSince(start)) }
                .task {
                    try? await Task.sleep(for: .seconds(TickBurst.seconds))
                    isOver = true
                }
        }
    }
}

// MARK: - The end

/// The user's own controls, shown one after the other.
struct DoneStep: View {
    let controller: Controller
    let pad: Pad
    let app: String?

    var body: some View {
        VStack(spacing: 22) {
            VStack(spacing: 6) {
                Text("You're ready!").font(.system(size: 44, weight: .bold))
                Text(pad.apps.isEmpty ? "Hold \(controller.preferences.holdKey.name) in any app." : "Go to \(app.map(InstalledApp.name) ?? pad.name) and hold \(controller.preferences.holdKey.name).")
                    .font(.title3).foregroundStyle(.secondary)
            }
            DemoClock { PadTour(controller: controller, pad: pad, time: $0) }
            HStack(spacing: 14) {
                menuBar
                SettingLabel("Rim lives in the menu bar", "Click its picture to change something or pause Rim.")
                Spacer(minLength: 0)
            }
            .frame(maxWidth: 520)
            LoginToggle().frame(maxWidth: 520)
        }
        .frame(maxWidth: .infinity)
    }

    private var menuBar: some View {
        HStack(spacing: 11) {
            Image(nsImage: MenuBarIcon.image)
                .padding(.horizontal, 7)
                .padding(.vertical, 3)
                .foregroundStyle(.white)
                .background(Color.rim, in: .rect(cornerRadius: 5))
            Image(systemName: "wifi")
            Image(systemName: "battery.75percent")
            Text("9:41").monospacedDigit()
        }
        .font(.callout)
        .foregroundStyle(.secondary)
        .padding(.leading, 5)
        .padding(.trailing, 11)
        .frame(height: 34)
        .background(.primary.opacity(0.07), in: .rect(cornerRadius: 8, style: .continuous))
        .accessibilityHidden(true)
    }
}

struct PadTour: View {
    let controller: Controller
    let pad: Pad
    let time: Double

    private var stops: [(move: DemoMove, how: String, what: String)] {
        let slides: [(PadPart, EdgeControl, String)] = [(.left, pad.left, "Slide on the left"), (.right, pad.right, "Slide on the right"), (.bottom, pad.bottom, "Slide along the bottom")]
        return slides.filter { $0.1 != .off }.map { (.slide($0.0), $0.2, $0.1.title) }
            + pad.buttons.enumerated().map { (.tap($0.offset, of: pad.buttons.count), "Tap on top", $0.element.title) }
    }

    var body: some View {
        let stops = stops
        if stops.isEmpty {
            stage(nil)
        } else {
            let index = Int(time / DemoMove.seconds) % stops.count, stop = stops[index]
            VStack(spacing: 14) {
                stage(stop.move.frame(at: time, edge: controller.edgeShare))
                HStack(spacing: 8) {
                    Text(stop.how).foregroundStyle(.secondary)
                    Text(stop.what).fontWeight(.semibold)
                }
                .font(.title3)
                .id(index)
                .transition(.opacity)
                .animation(.easeOut(duration: 0.2), value: index)
            }
        }
    }

    private func stage(_ frame: DemoFrame?) -> some View {
        // The user can try it here too.
        PadStage(controller: controller, pad: pad, demo: controller.live.isHeld ? nil : frame)
            .frame(maxWidth: 430)
            .background { Celebration() }
    }
}
