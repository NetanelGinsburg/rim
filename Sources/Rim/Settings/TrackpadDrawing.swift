import RimCore
import SwiftUI

/// The trackpad to scale: edge width and step marks are where the finger feels them.
struct TrackpadDrawing: View {
    let controller: Controller
    let pad: Pad
    /// Nothing can be selected without one.
    var part: Binding<PadPart>?
    var onAddButton: (() -> Void)?
    /// Pictures only, for the menu.
    var isCompact = false
    /// Shown in place of what the user does.
    var demo: DemoFrame?

    private static let surface = Trackpad.shared.surface

    var body: some View {
        GeometryReader { geometry in
            let scale = geometry.size.width / Self.surface.width
            let stride = scale * controller.preferences.speed.stretch
            let edge = controller.preferences.edge * scale
            VStack(spacing: 0) {
                buttons.frame(height: edge)
                line(vertical: false)
                HStack(spacing: 0) {
                    EdgeStrip(control: pad.left, isVertical: true, stride: stride, isSelected: isActive(.left)) { select(.left) }
                        .frame(width: edge)
                    line(vertical: true)
                    VStack(spacing: 0) {
                        middle.frame(maxWidth: .infinity, maxHeight: .infinity)
                        line(vertical: false)
                        EdgeStrip(control: pad.bottom, isVertical: false, stride: stride, isSelected: isActive(.bottom)) {
                            select(.bottom)
                        }
                        .frame(height: edge)
                    }
                    line(vertical: true)
                    EdgeStrip(control: pad.right, isVertical: true, stride: stride, isSelected: isActive(.right)) { select(.right) }
                        .frame(width: edge)
                }
            }
            .background(Color(nsColor: .controlBackgroundColor))
            .overlay { 
                if let demo {
                    DemoFinger(frame: demo, size: isCompact ? 24 : 34)
                } else {
                    FingerDots(controller: controller, size: isCompact ? 18 : 34)
                }
            }
            .clipShape(.rect(cornerRadius: 14, style: .continuous))
            .overlay {
                RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Color(nsColor: .tertiaryLabelColor))
            }
            .overlay {
                // The rim is awake while the key is held.
                RoundedRectangle(cornerRadius: 14, style: .continuous).strokeBorder(Color.rim, lineWidth: 3)
                    .opacity(controller.live.isHeld && demo == nil ? 1 : 0)
                    .animation(.easeOut(duration: 0.15), value: controller.live.isHeld)
                    .allowsHitTesting(false)
            }
        }
        .onAppear { controller.watchers += 1 }
        .onDisappear { controller.watchers -= 1 }
        .aspectRatio(Self.surface.width / Self.surface.height, contentMode: .fit)
    }

    @ViewBuilder private var buttons: some View {
        if pad.buttons.isEmpty {
            Group {
                if let onAddButton {
                    Button("Add a button", systemImage: "plus", action: onAddButton).buttonStyle(.borderless).tint(.rimText)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        } else {
            HStack(spacing: 0) {
                ForEach(Array(pad.buttons.enumerated()), id: \.offset) { index, button in
                    if index > 0 { line(vertical: true) }
                    ZoneButton(isSelected: isActive(.button(index)), label: button.title) { select(.button(index)) } content: {
                        HStack(spacing: 7) {
                            Image(systemName: button.symbol).font(.system(size: 15, weight: .medium))
                            if !isCompact { Text(button.title).lineLimit(1).truncationMode(.tail) }
                        }
                        .padding(.horizontal, 10)
                    }
                }
            }
        }
    }

    /// Names sit next to the edge they belong to.
    private var middle: some View {
        ZStack {
            if !isCompact { Text(controller.preferences.drawsShapes && controller.store.library.shapes.contains(where: \.isOn) ? "Draw a shape" : "Normal trackpad").foregroundStyle(.tertiary) }
            HStack {
                Text(pad.left.title)
                Spacer()
                Text(pad.right.title)
            }
            Text(pad.bottom.title).frame(maxHeight: .infinity, alignment: .bottom)
        }
        .foregroundStyle(.secondary)
        .padding(12)
        .allowsHitTesting(false)
    }

    /// Selected while editing, or under the finger.
    private func isActive(_ zone: PadPart) -> Bool {
        if let part { return part.wrappedValue == zone }
        if let demo { return demo.part == zone }
        guard controller.live.pad.id == pad.id else { return false }
        return switch zone {
        case .left: controller.live.zone == .left
        case .right: controller.live.zone == .right
        case .bottom: controller.live.zone == .bottom
        case .button(let index): controller.live.button == index
        }
    }

    private func select(_ zone: PadPart) { part?.wrappedValue = zone }

    private func line(vertical: Bool) -> some View {
        Rectangle().fill(Color(nsColor: .separatorColor))
            .frame(width: vertical ? 1 : nil, height: vertical ? nil : 1)
    }
}

private struct FingerDots: View {
    let controller: Controller
    let size: Double

    var body: some View {
        GeometryReader { geometry in
            ForEach(controller.fingers, id: \.id) { finger in
                Circle()
                    .fill(.white)
                    .overlay { Circle().strokeBorder(Color.rim, lineWidth: 3) }
                    .frame(width: size, height: size)
                    .position(x: finger.x * geometry.size.width, y: (1 - finger.y) * geometry.size.height)
            }
        }
        .allowsHitTesting(false)
    }
}

private struct DemoFinger: View {
    let frame: DemoFrame
    let size: Double

    var body: some View {
        GeometryReader { geometry in
            if let finger = frame.finger {
                Circle()
                    .fill(.white)
                    .overlay { Circle().strokeBorder(Color.rim, lineWidth: 3) }
                    .shadow(color: .black.opacity(0.25), radius: frame.isTouching ? 2 : 6, y: frame.isTouching ? 1 : 4)
                    .frame(width: size, height: size)
                    // Higher above the trackpad looks bigger.
                    .scaleEffect(frame.isTouching ? 1 : 1.25)
                    .opacity(frame.isTouching ? 1 : 0.6)
                    .animation(.easeOut(duration: 0.15), value: frame.isTouching)
                    .position(x: finger.x * geometry.size.width, y: (1 - finger.y) * geometry.size.height)
                    .transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.2), value: frame.finger == nil)
        .allowsHitTesting(false)
    }
}

private struct EdgeStrip: View {
    let control: EdgeControl
    let isVertical: Bool
    /// Points for each millimetre a control asks for.
    let stride: Double
    let isSelected: Bool
    let select: () -> Void

    var body: some View {
        ZoneButton(isSelected: isSelected, label: control.title, action: select) {
            let layout = isVertical ? AnyLayout(VStackLayout(spacing: 10)) : AnyLayout(HStackLayout(spacing: 10))
            layout {
                symbol(isVertical ? symbols.forward : symbols.back)
                marks
                symbol(isVertical ? symbols.back : symbols.forward)
            }
            .padding(isVertical ? .vertical : .horizontal, 16)
        }
    }

    private var symbols: (back: String, forward: String) {
        switch control {
        case .steps(let steps): (steps.back.symbol, steps.forward.symbol)
        case .apps: ("chevron.left", "chevron.right")
        case .off: ("", "")
        }
    }

    @ViewBuilder private func symbol(_ name: String) -> some View {
        if !name.isEmpty { Image(systemName: name).font(.system(size: 15, weight: .medium)).frame(width: 22, height: 22) }
    }

    /// One mark for every tick the finger will feel.
    private var marks: some View {
        Canvas { context, size in
            let millimetres: Double
            switch control {
            case .steps(let steps): millimetres = steps.spacing
            case .apps: millimetres = PadEngine.appSpacing
            case .off: return
            }
            let gap = millimetres * stride
            let length = isVertical ? size.height : size.width, middle = length / 2
            let across = (isVertical ? size.width : size.height) / 2
            let reach = Int(middle / gap)
            for index in -reach...max(reach, -reach) {
                let position = middle + Double(index) * gap
                let half = index == 0 ? 9.0 : 5.0
                let mark = isVertical
                    ? CGRect(x: across - half, y: position - 0.75, width: half * 2, height: 1.5)
                    : CGRect(x: position - 0.75, y: across - half, width: 1.5, height: half * 2)
                context.fill(Path(mark), with: .foreground)
            }
        }
        .opacity(isSelected ? 0.9 : 0.45)
    }
}

private struct ZoneButton<Content: View>: View {
    let isSelected: Bool
    let label: String
    let action: () -> Void
    @ViewBuilder let content: Content
    @State private var isHovered = false

    init(isSelected: Bool, label: String, action: @escaping () -> Void, @ViewBuilder content: () -> Content) {
        self.isSelected = isSelected
        self.label = label
        self.action = action
        self.content = content()
    }

    var body: some View {
        Button(action: action) {
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .contentShape(.rect)
                .foregroundStyle(isSelected ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
                .background(isSelected ? AnyShapeStyle(Color.rim) : AnyShapeStyle(.primary.opacity(isHovered ? 0.06 : 0)))
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .accessibilityLabel(label)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
