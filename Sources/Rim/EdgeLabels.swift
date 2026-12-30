import AppKit
import RimCore
import SwiftUI

// What each slide does, shown at the left, right and bottom of the screen while the key is held. Off until the user turns it on.

@MainActor @Observable
final class EdgeLabels {
    private(set) var isShown = false
    private(set) var pad = Pad.everyday
    private(set) var zone: PadZone?
    /// Where the last step went, while the finger is still down.
    private(set) var isForward: Bool?
    @ObservationIgnored var isEnabled = false
    @ObservationIgnored private var panel: NSPanel?
    @ObservationIgnored private var pending: Task<Void, Never>?

    func update(_ snapshot: PadEngine.Snapshot) {
        // Out of the way of a drawing, and of the screenshot that a shape or a button may take.
        let isWanted = isEnabled && snapshot.isHeld && snapshot.stroke.isEmpty && snapshot.drawing == nil && snapshot.ranButton == nil
        guard isWanted else { return hide() }
        pad = snapshot.pad
        zone = snapshot.zone
        isForward = snapshot.steps == 0 ? nil : snapshot.isForward
        guard !isShown else { return }
        if [.left, .right, .bottom].contains(snapshot.zone) {
            show()
        } else if pending == nil {
            // An ordinary shortcut with the same key must not flash them.
            pending = Task { [weak self] in
                try? await Task.sleep(for: NotchModel.hintDelay)
                if !Task.isCancelled { self?.show() }
            }
        }
    }

    private func show() {
        pending?.cancel()
        pending = nil
        place()
        isShown = true
    }

    private func hide() {
        pending?.cancel()
        pending = nil
        guard isShown else { return }
        isShown = false
        zone = nil
        isForward = nil
        Task { [weak self] in
            try? await Task.sleep(for: .milliseconds(200)) // until it has faded
            if let self, !self.isShown { self.panel?.orderOut(nil) }
        }
    }

    /// On the screen being worked on. Clicks pass straight through.
    private func place() {
        guard let screen = NSScreen.main else { return }
        let panel = panel ?? NotchPanel.overlay()
        self.panel = panel
        // A visible Dock pushes the labels away from its edge.
        let free = screen.visibleFrame, all = screen.frame
        let insets = EdgeInsets(top: 0, leading: free.minX - all.minX, bottom: free.minY - all.minY, trailing: all.maxX - free.maxX)
        panel.contentView = NSHostingView(rootView: LiveEdgeLabels(labels: self, insets: insets))
        panel.setFrame(all, display: true)
        panel.orderFrontRegardless()
    }
}

private struct LiveEdgeLabels: View {
    let labels: EdgeLabels
    let insets: EdgeInsets

    var body: some View {
        EdgeLabelsView(pad: labels.pad, zone: labels.zone, isForward: labels.isForward, isShown: labels.isShown, insets: insets)
    }
}

/// Also drawn small, on the pictures of a screen.
struct EdgeLabelsView: View {
    let pad: Pad
    let zone: PadZone?
    let isForward: Bool?
    let isShown: Bool
    var insets = EdgeInsets()
    var scale = 1.0
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        ZStack {
            label(pad.left, .left, .leading, insets.leading)
            label(pad.right, .right, .trailing, insets.trailing)
            label(pad.bottom, .bottom, .bottom, insets.bottom)
        }
        .animation(isShown ? .timingCurve(0.23, 1, 0.32, 1, duration: 0.18) : .easeOut(duration: 0.12), value: isShown)
        .allowsHitTesting(false)
    }

    @ViewBuilder private func label(_ control: EdgeControl, _ side: PadZone, _ edge: Edge, _ inset: Double) -> some View {
        if control != .off {
            let away = isShown || reduceMotion ? 0 : 12 * scale
            EdgeLabel(control: control, side: side, isActive: zone == side, isForward: zone == side ? isForward : nil, isAttached: inset < 1, scale: scale)
                .padding(.init(edge), inset < 1 ? 0 : inset + 8)
                .offset(x: side == .left ? -away : side == .right ? away : 0, y: side == .bottom ? away : 0)
                .opacity(isShown ? 1 : 0)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: side == .left ? .leading : side == .right ? .trailing : .bottom)
        }
    }
}

/// Grows out of the edge of the screen like the display under the notch, with both ways to slide.
private struct EdgeLabel: View {
    let control: EdgeControl
    let side: PadZone
    let isActive: Bool
    let isForward: Bool?
    let isAttached: Bool
    let scale: Double

    private var isVertical: Bool { side != .bottom }

    var body: some View {
        let layout = isVertical ? AnyLayout(VStackLayout(spacing: 6 * scale)) : AnyLayout(HStackLayout(spacing: 6 * scale))
        layout {
            way(isVertical ? ways.forward : ways.back, isForward: isVertical)
            marks
            way(isVertical ? ways.back : ways.forward, isForward: !isVertical)
        }
        .padding(6 * scale)
        .background(.black, in: UnevenRoundedRectangle(cornerRadii: corners, style: .continuous))
        // Black on a black window would have no edge.
        .overlay { UnevenRoundedRectangle(cornerRadii: corners, style: .continuous).strokeBorder(.white.opacity(0.14)) }
        .foregroundStyle(.white)
    }

    private var corners: RectangleCornerRadii {
        let round = 18 * scale
        guard isAttached else { return .init(topLeading: round, bottomLeading: round, bottomTrailing: round, topTrailing: round) }
        return switch side {
        case .left: .init(bottomTrailing: round, topTrailing: round)
        case .right: .init(topLeading: round, bottomLeading: round)
        default: .init(topLeading: round, topTrailing: round)
        }
    }

    private var ways: (back: (String, String), forward: (String, String)) {
        switch control {
        case .steps(let steps): ((steps.back.title, steps.back.symbol), (steps.forward.title, steps.forward.symbol))
        case .apps: (("Previous app", "chevron.left"), ("Next app", "chevron.right"))
        case .off: (("", ""), ("", ""))
        }
    }

    private func way(_ way: (title: String, symbol: String), isForward: Bool) -> some View {
        let isRunning = self.isForward == isForward
        return VStack(spacing: 4 * scale) {
            Image(systemName: way.symbol).font(.system(size: 17 * scale, weight: .medium)).frame(height: 20 * scale)
            Text(way.title)
                .font(.system(size: 11 * scale, weight: isRunning ? .semibold : .regular))
                .lineLimit(2)
                .multilineTextAlignment(.center)
        }
        .foregroundStyle(.white.opacity(isActive ? 1 : 0.8))
        .padding(.horizontal, 6 * scale)
        .frame(width: (isVertical ? 84 : 104) * scale, height: (isVertical ? 66 : 54) * scale)
        .background(isRunning ? Color.rim : .clear, in: .rect(cornerRadius: 12 * scale, style: .continuous))
    }

    /// The same marks as on the drawing of the trackpad.
    private var marks: some View {
        let layout = isVertical ? AnyLayout(VStackLayout(spacing: 5 * scale)) : AnyLayout(HStackLayout(spacing: 5 * scale))
        return layout {
            ForEach(0..<5, id: \.self) { index in
                let long = (index == 2 ? 14.0 : 8) * scale
                Rectangle().frame(width: isVertical ? long : 1.5 * scale, height: isVertical ? 1.5 * scale : long)
            }
        }
        .foregroundStyle(.white.opacity(isActive ? 0.9 : 0.45))
        .accessibilityHidden(true)
    }
}
