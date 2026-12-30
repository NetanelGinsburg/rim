import RimCore
import SwiftUI

struct NotchView: View {
    let model: NotchModel
    let notch: CGSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    /// boringNotch may draw over the notch's own row, so everything sits below it.
    private var contentSize: CGSize {
        switch model.display {
        case .buttons: CGSize(width: max(notch.width + 40, Double(model.buttons.count) * 112 + 24), height: 64)
        case .steps: CGSize(width: max(notch.width + 40, 280), height: 58)
        case .apps: CGSize(width: max(notch.width + 40, Double(model.appIcons.count) * 48 + 24), height: 78)
        case .drawing: CGSize(width: max(notch.width + 40, 200), height: 92)
        case .drawn: CGSize(width: max(notch.width + 40, 280), height: 58)
        case nil: CGSize(width: notch.width, height: 0)
        }
    }

    var body: some View {
        ZStack(alignment: .top) {
            NotchShape(cornerRadius: model.display == nil ? 10 : 20)
                .fill(.black)
                .frame(width: contentSize.width, height: notch.height + contentSize.height)
            content
                .frame(width: contentSize.width, height: contentSize.height)
                .padding(.top, notch.height)
        }
        .opacity(model.display == nil ? 0 : 1)
        .animation(motion, value: model.display == nil)
        .animation(motion, value: contentSize)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .foregroundStyle(.white)
    }

    private var motion: Animation? {
        if reduceMotion { return .easeOut(duration: 0.12) }
        // Opens with a little life, leaves quickly.
        return model.display == nil ? .easeOut(duration: 0.14) : .spring(duration: 0.26, bounce: 0.12)
    }

    @ViewBuilder private var content: some View {
        switch model.display {
        case .buttons(let touched, let ran):
            ButtonRow(buttons: model.buttons, touched: touched, ran: ran).transition(.opacity)
        case .steps(let control, let count, let isForward):
            StepView(control: control, count: count, isForward: isForward).transition(.opacity)
        case .apps(let selection):
            AppRow(icons: model.appIcons, names: model.appNames, selection: selection).transition(.opacity)
        case .drawing(let stroke):
            ShapePath(points: stroke, area: Trackpad.shared.surface)
                .stroke(.white, style: .init(lineWidth: 3, lineCap: .round, lineJoin: .round))
                .aspectRatio(Trackpad.shared.surface.width / Trackpad.shared.surface.height, contentMode: .fit)
                .padding(.bottom, 14)
        case .drawn(let drawing):
            DrawnView(drawing: drawing).transition(.opacity)
        case nil:
            EmptyView()
        }
    }
}

/// What a drawing was taken for.
private struct DrawnView: View {
    let drawing: PadEngine.Drawing

    var body: some View {
        HStack(spacing: 12) {
            switch drawing {
            case .ran(let shape):
                ShapeGlyph(shape: shape, lineWidth: 2.5).frame(width: 26, height: 26)
                Text(shape.command.title).font(.system(size: 13, weight: .medium)).lineLimit(1)
            case .unknown:
                Image(systemName: "questionmark").font(.system(size: 14, weight: .medium))
                Text("No shape like that").font(.system(size: 13, weight: .medium))
            }
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 12)
    }
}

private struct ButtonRow: View {
    let buttons: [Command]
    let touched: Int?
    let ran: Int?

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(buttons.enumerated()), id: \.offset) { index, button in
                let isActive = index == touched || index == ran
                VStack(spacing: 5) {
                    Image(systemName: index == ran ? "checkmark" : button.symbol)
                        .font(.system(size: 16, weight: .medium))
                        .frame(height: 18)
                    Text(button.title)
                        .font(.system(size: 11, weight: isActive ? .semibold : .regular))
                        .lineLimit(1)
                }
                .foregroundStyle(.white.opacity(isActive ? 1 : 0.72))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(isActive ? Color.rim : .clear, in: .rect(cornerRadius: 10))
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, 2)
        .padding(.bottom, 12)
    }
}

/// One line per step, moving with the finger like the scale on a dial.
private struct StepView: View {
    let control: StepControl
    let count: Int
    let isForward: Bool

    private var direction: Command { isForward ? control.forward : control.back }

    var body: some View {
        VStack(spacing: 8) {
            HStack(spacing: 8) {
                Image(systemName: count == 0 ? "arrow.up.and.down.and.arrow.left.and.right" : direction.symbol)
                    .font(.system(size: 14, weight: .medium))
                    .frame(width: 20)
                Text(count == 0 ? control.title : direction.title)
                    .font(.system(size: 13, weight: .medium))
                Spacer()
                if count != 0 {
                    Text(count > 0 ? "+\(count)" : "−\(-count)")
                        .font(.system(size: 13, weight: .medium))
                        .monospacedDigit()
                        .foregroundStyle(.white.opacity(0.72))
                }
            }
            Scale(position: Double(count))
                .frame(height: 12)
                .animation(.easeOut(duration: 0.1), value: count)
        }
        .padding(.horizontal, 20)
        .padding(.bottom, 12)
    }
}

private struct Scale: View, Animatable {
    var position: Double
    nonisolated var animatableData: Double {
        get { position }
        set { position = newValue }
    }

    var body: some View {
        Canvas { context, size in
            let gap = 10.0, middle = size.width / 2
            let reach = Int(middle / gap) + 1
            for index in (Int(position) - reach)...(Int(position) + reach) {
                let x = middle + (Double(index) - position) * gap
                let isStart = index == 0
                let height = isStart ? size.height : size.height * 0.5
                context.fill(
                    Path(CGRect(x: x - 0.75, y: size.height - height, width: 1.5, height: height)),
                    with: .color(.white.opacity(isStart ? 0.8 : 0.35)))
            }
            context.fill(
                Path(roundedRect: CGRect(x: middle - 1.5, y: 0, width: 3, height: size.height), cornerRadius: 1.5),
                with: .color(.rim))
        }
    }
}

private struct AppRow: View {
    let icons: [NSImage]
    let names: [String]
    let selection: Int

    var body: some View {
        VStack(spacing: 4) {
            HStack(spacing: 4) {
                ForEach(icons.indices, id: \.self) { index in
                    Image(nsImage: icons[index])
                        .resizable()
                        .frame(width: 36, height: 36)
                        .padding(4)
                        .background(.white.opacity(index == selection ? 0.24 : 0), in: .rect(cornerRadius: 10))
                }
            }
            Text(names.indices.contains(selection) ? names[selection] : "")
                .font(.system(size: 11, weight: .medium))
                .lineLimit(1)
        }
        .padding(.horizontal, 12)
        .padding(.bottom, 10)
    }
}

/// Flat along the screen's edge, round at the bottom, like the notch itself.
private struct NotchShape: Shape {
    var cornerRadius: Double
    var animatableData: Double {
        get { cornerRadius }
        set { cornerRadius = newValue }
    }

    func path(in rect: CGRect) -> Path {
        Path(roundedRect: rect, cornerRadii: .init(bottomLeading: cornerRadius, bottomTrailing: cornerRadius), style: .continuous)
    }
}
