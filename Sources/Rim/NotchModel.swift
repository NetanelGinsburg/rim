import AppKit
import RimCore

@MainActor @Observable
final class NotchModel {
    enum Display: Equatable {
        case buttons(touched: Int?, ran: Int?)
        case steps(StepControl, count: Int, isForward: Bool)
        case apps(selection: Int)
        case drawing([CGPoint])
        case drawn(PadEngine.Drawing)
    }

    private(set) var display: Display?
    @ObservationIgnored var isEnabled = true
    private(set) var buttons: [Command] = []
    private(set) var padName = ""
    private(set) var appIcons: [NSImage] = []
    private(set) var appNames: [String] = []
    private var pending: Task<Void, Never>?

    /// Holding right ⌘ for an ordinary shortcut must not flash the notch.
    static let hintDelay = Duration.milliseconds(350)
    private static let linger = Duration.milliseconds(600)

    func update(_ snapshot: PadEngine.Snapshot, switcher: AppSwitcher) {
        if snapshot.zone != nil || display == nil {
            buttons = snapshot.pad.buttons
            padName = snapshot.pad.name
        }
        switch snapshot.zone {
        case .top:
            show(.buttons(touched: snapshot.button, ran: nil))
        case .left: show(snapshot.pad.left, snapshot, switcher)
        case .right: show(snapshot.pad.right, snapshot, switcher)
        case .bottom: show(snapshot.pad.bottom, snapshot, switcher)
        case .middle:
            show(snapshot.stroke.isEmpty ? nil : .drawing(snapshot.stroke))
        case nil:
            if let ran = snapshot.ranButton, display != .buttons(touched: nil, ran: ran) {
                show(.buttons(touched: nil, ran: ran))
                settle(held: snapshot.isHeld)
            } else if let drawing = snapshot.drawing, display != .drawn(drawing) {
                show(.drawn(drawing))
                settle(held: snapshot.isHeld)
            } else if snapshot.isHeld {
                if pending == nil { settle(held: true) }
            } else if snapshot.ranButton == nil, snapshot.drawing == nil, !isShowingResult {
                show(nil)
            }
        }
    }

    func present(_ display: Display, pad: Pad, switcher: AppSwitcher) {
        buttons = pad.buttons
        padName = pad.name
        loadApps(switcher)
        self.display = display
    }

    private var isShowingResult: Bool {
        switch display {
        case .buttons(_, ran: .some), .drawn: true
        default: false
        }
    }

    private func show(_ control: EdgeControl, _ snapshot: PadEngine.Snapshot, _ switcher: AppSwitcher) {
        switch control {
        case .steps(let step): show(.steps(step, count: snapshot.steps, isForward: snapshot.isForward))
        case .apps:
            loadApps(switcher)
            show(.apps(selection: switcher.selection))
        case .off: show(nil)
        }
    }

    private func loadApps(_ switcher: AppSwitcher) {
        let names = switcher.choices.map { $0.localizedName ?? "" }
        guard names != appNames else { return }
        appNames = names
        appIcons = switcher.choices.map { $0.icon ?? NSImage() }
    }

    private func show(_ new: Display?) {
        pending?.cancel()
        pending = nil
        let new = isEnabled ? new : nil
        if new != display { display = new }
    }

    /// Keeps the last thing on screen for a moment, then shows the buttons if the key is still down.
    private func settle(held: Bool) {
        pending?.cancel()
        let delay = display == nil ? Self.hintDelay : Self.linger
        pending = Task { [weak self] in
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled, let self else { return }
            self.pending = nil
            self.display = held && self.isEnabled ? .buttons(touched: nil, ran: nil) : nil
        }
    }

    func keyReleased() {
        if isShowingResult { settle(held: false) } else { show(nil) }
    }
}
