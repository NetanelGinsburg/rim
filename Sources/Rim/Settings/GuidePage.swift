import RimCore
import SwiftUI

/// Learn by doing: each step ticks itself off when the finger does it.
struct GuidePage: View {
    let controller: Controller
    @State private var hasHeld = false
    @State private var hasSlid = false
    @State private var hasTapped = false

    private var key: String { controller.preferences.holdKey.name }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("How to use Rim").font(.title2.weight(.semibold))
                    Text("Try it here. While this window is in front, nothing is pressed for real.").foregroundStyle(.secondary)
                }
                TrackpadDrawing(controller: controller, pad: controller.store.library.everyday)
                    .frame(maxWidth: 560)
                    .frame(maxWidth: .infinity)
                VStack(alignment: .leading, spacing: 0) {
                    GuideStep(
                        number: 1, isDone: hasHeld, title: "Hold \(key)",
                        text: "Keep it down. The edges of your trackpad are now controls.") {
                        KeyRow(key: controller.preferences.holdKey, isHeld: controller.live.isHeld)
                    }
                    Divider()
                    GuideStep(
                        number: 2, isDone: hasSlid, title: "Slide along an edge",
                        text: "Left, right or bottom. Every tick you feel is one step, and sliding back takes it back.") { EmptyView() }
                    Divider()
                    GuideStep(
                        number: 3, isDone: hasTapped, title: "Tap a button on the top edge",
                        text: "It runs when you lift your finger. Changed your mind? Slide down first, then lift.") { EmptyView() }
                }
                VStack(alignment: .leading, spacing: 8) {
                    Text("Good to know").font(.headline)
                    Text("Let go of \(key) and everything is a normal trackpad again. The middle and two-finger scrolling always are.")
                    Text("The controls change with the app you're in. Choose an app on the left to see its pad, or add one.")
                    Text("To change a button, click it and pick what it does. You can describe what you want in your own words.")
                }
                .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.horizontal, 24)
            .padding(.top, 4)
            .padding(.bottom, 24)
        }
        .onChange(of: controller.live) { _, live in
            if live.isHeld { hasHeld = true }
            if live.steps != 0 { hasSlid = true }
            if live.ranButton != nil { hasTapped = true }
        }
    }
}

private struct GuideStep<Picture: View>: View {
    let number: Int
    let isDone: Bool
    let title: String
    let text: String
    @ViewBuilder let picture: Picture

    var body: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle().fill(isDone ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.primary.opacity(0.08)))
                if isDone {
                    Image(systemName: "checkmark").font(.system(size: 12, weight: .bold)).foregroundStyle(.white)
                } else {
                    Text("\(number)").font(.system(size: 13, weight: .semibold)).monospacedDigit()
                }
            }
            .frame(width: 26, height: 26)
            .accessibilityLabel(isDone ? "Done" : "Step \(number)")
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(text).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 12)
            picture
        }
        .padding(.vertical, 12)
        .animation(.easeOut(duration: 0.15), value: isDone)
    }
}

/// The bottom right of a MacBook keyboard, or the left for fn.
private struct KeyRow: View {
    let key: HoldKey
    let isHeld: Bool

    var body: some View {
        HStack(spacing: 4) {
            switch key {
            case .fn:
                cap("fn", 30, isKey: true)
                cap("⌃", 30)
                cap("⌥", 30)
                cap("⌘", 38)
            default:
                cap("", 64)
                cap("⌘", 38, isKey: key == .rightCommand)
                cap("⌥", 30, isKey: key == .rightOption)
            }
        }
        .accessibilityHidden(true)
    }

    private func cap(_ label: String, _ width: Double, isKey: Bool = false) -> some View {
        Text(label)
            .font(.system(size: 13, weight: .medium))
            .foregroundStyle(isKey ? .white : .secondary)
            .frame(width: width, height: 30)
            .background(isKey ? AnyShapeStyle(Color.accentColor) : AnyShapeStyle(.primary.opacity(0.08)), in: .rect(cornerRadius: 5))
            .scaleEffect(isKey && isHeld ? 0.93 : 1)
            .animation(.easeOut(duration: 0.1), value: isHeld)
    }
}
