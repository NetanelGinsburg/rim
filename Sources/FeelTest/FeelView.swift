import RimCore
import SwiftUI

struct FeelView: View {
    @Bindable var model: FeelModel

    var body: some View {
        VStack(alignment: .leading, spacing: 24) {
            if model.isSupported {
                instruction
                PadView(model: model)
                    .frame(width: 600, height: 600 * model.surface.height / model.surface.width)
                controls
            } else {
                ContentUnavailableView(
                    "No vibrating trackpad found",
                    systemImage: "rectangle.and.hand.point.up.left",
                    description: Text("This test needs a MacBook trackpad or a Magic Trackpad."))
                    .frame(width: 600, height: 400)
            }
        }
        .padding(28)
    }

    private var instruction: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(model.isHolding ? "Slide on the right edge, or along the top" : "Hold the right ⌘ key")
                .font(.title2.weight(.semibold))
            Text("This is only a test. Your volume and your Mac stay as they are.")
                .foregroundStyle(.secondary)
        }
    }

    private var controls: some View {
        Grid(alignment: .leadingFirstTextBaseline, horizontalSpacing: 20, verticalSpacing: 14) {
            GridRow {
                Text("Strength")
                Picker("Strength", selection: $model.feel) {
                    Text("Light").tag(Feel.light)
                    Text("Rises with level").tag(Feel.rising)
                    Text("Heavy").tag(Feel.heavy)
                }
                .pickerStyle(.segmented)
            }
            GridRow {
                Text("Ticks per slide")
                Picker("Ticks per slide", selection: $model.steps) {
                    ForEach([10, 20, 40], id: \.self) { Text("\($0)").tag($0) }
                }
                .pickerStyle(.segmented)
            }
            GridRow {
                Text("Single ticks")
                VStack(alignment: .leading, spacing: 8) {
                    HStack(spacing: 6) {
                        ForEach(1...Waveform.allCases.count, id: \.self) { number in
                            Text("\(number)")
                                .monospacedDigit()
                                .frame(width: 30, height: 26)
                                .foregroundStyle(model.lastSample == number ? Color.white : .primary)
                                .background(
                                    model.lastSample == number ? Color.accentColor : Color.primary.opacity(0.07),
                                    in: .rect(cornerRadius: 5))
                        }
                    }
                    Text("Rest a finger on the trackpad and press 1 to 8 on the keyboard.")
                        .foregroundStyle(.secondary)
                }
            }
        }
        .labelsHidden()
        .frame(width: 600, alignment: .leading)
    }
}

/// The trackpad in its real proportions, with the zones at their real size.
private struct PadView: View {
    let model: FeelModel

    var body: some View {
        GeometryReader { proxy in
            let size = proxy.size
            let layout = model.engine.layout
            let side = size.width * layout.sideWidth
            let top = size.height * layout.topHeight

            ZStack(alignment: .topLeading) {
                Color.primary.opacity(0.04)
                ButtonRow(model: model)
                    .frame(width: size.width, height: top)
                LevelEdge(level: model.snapshot.level, steps: model.steps, isActive: model.snapshot.zone == .right)
                    .frame(width: side, height: size.height - top)
                    .offset(x: size.width - side, y: top)
                Text("\(Int((model.snapshot.level * 100).rounded()))")
                    .font(.system(size: 34, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(model.snapshot.zone == .right ? .primary : .secondary)
                    .frame(width: 90, alignment: .trailing)
                    .position(x: size.width - side - 65, y: top + (size.height - top) / 2)
                if let finger = model.snapshot.finger {
                    Circle()
                        .fill(.background)
                        .stroke(Color.primary.opacity(0.7), lineWidth: 1.5)
                        .frame(width: 22, height: 22)
                        .position(x: finger.x * size.width, y: (1 - finger.y) * size.height)
                }
            }
            .clipShape(.rect(cornerRadius: 14))
            .overlay { RoundedRectangle(cornerRadius: 14).strokeBorder(Color.primary.opacity(0.18)) }
            .opacity(model.isHolding ? 1 : 0.6)
        }
        .accessibilityElement()
        .accessibilityLabel("Trackpad, level \(Int(model.snapshot.level * 100)) percent")
    }
}

/// Every line is one tick you should feel.
private struct LevelEdge: View {
    let level: Double
    let steps: Int
    let isActive: Bool

    var body: some View {
        Canvas { context, size in
            context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(.primary.opacity(0.05)))
            let filled = CGRect(x: 0, y: size.height * (1 - level), width: size.width, height: size.height * level)
            context.fill(Path(filled), with: .color(isActive ? .accentColor : .primary.opacity(0.28)))
            for step in 1..<steps {
                let y = size.height * (1 - Double(step) / Double(steps))
                let isFilled = Double(step) / Double(steps) < level
                context.fill(
                    Path(CGRect(x: size.width * 0.3, y: y - 0.5, width: size.width * 0.4, height: 1)),
                    with: .color(isFilled && isActive ? .white.opacity(0.7) : .primary.opacity(0.3)))
            }
        }
        .overlay(alignment: .leading) { Color.primary.opacity(0.15).frame(width: 1) }
    }
}

private struct ButtonRow: View {
    let model: FeelModel

    var body: some View {
        HStack(spacing: 0) {
            ForEach(Array(FeelModel.buttons.enumerated()), id: \.offset) { index, button in
                let isTouched = model.snapshot.button == index
                let isChosen = model.snapshot.chosenButton == index
                VStack(spacing: 4) {
                    Image(systemName: isChosen ? "checkmark" : button.1).font(.system(size: 15))
                    Text(button.0).font(.system(size: 11))
                }
                .foregroundStyle(isTouched ? Color.white : .primary)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .background(isTouched ? Color.accentColor : .clear)
                .overlay(alignment: .trailing) {
                    if index < FeelModel.buttons.count - 1 { Color.primary.opacity(0.15).frame(width: 1) }
                }
            }
        }
        .background(Color.primary.opacity(0.05))
        .overlay(alignment: .bottom) { Color.primary.opacity(0.15).frame(height: 1) }
    }
}
