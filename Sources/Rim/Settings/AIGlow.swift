import SwiftUI

// The rainbow means one thing in Rim: an AI is involved. Nothing else uses these colors.

enum Spectrum {
    private static let colors: [(Double, Double, Double)] = [
        (1.00, 0.36, 0.60), (1.00, 0.60, 0.25), (0.98, 0.80, 0.27), (0.30, 0.84, 0.56), (0.24, 0.72, 1.00), (0.52, 0.47, 1.00),
    ]

    /// Goes round: 0 and 1 are the same color.
    static func color(_ position: Double) -> Color {
        let place = (position - position.rounded(.down)) * Double(colors.count)
        let index = Int(place) % colors.count, part = place - place.rounded(.down)
        let from = colors[index], to = colors[(index + 1) % colors.count]
        return Color(red: from.0 + (to.0 - from.0) * part, green: from.1 + (to.1 - from.1) * part, blue: from.2 + (to.2 - from.2) * part)
    }

    /// The whole rainbow from left to right, moved along by the phase.
    static func gradient(_ phase: Double) -> LinearGradient {
        LinearGradient(colors: (0...12).map { color(Double($0) / 12 - phase) }, startPoint: .leading, endPoint: .trailing)
    }
}

/// Gives its content a phase that goes from 0 to 1 again and again. It stands still if the user asked for less motion.
struct SpectrumClock<Content: View>: View {
    var seconds = 2.4
    @ViewBuilder let content: (Double) -> Content
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        TimelineView(.animation(minimumInterval: 1 / 60, paused: reduceMotion)) { time in
            let turns = time.date.timeIntervalSinceReferenceDate / seconds
            content(reduceMotion ? 0 : turns - turns.rounded(.down))
        }
    }
}

/// The rainbow on its way around the rim, with a little light around it.
struct SpectrumRim: View {
    let phase: Double
    let cornerRadius: Double
    var lineWidth = 2.0
    private let room = 14.0 // for the light, outside the shape

    var body: some View {
        Canvas { context, size in
            let area = CGRect(origin: .zero, size: size).insetBy(dx: room + lineWidth / 2, dy: room + lineWidth / 2)
            let rim = Path(roundedRect: area, cornerRadius: cornerRadius, style: .continuous)
            // Short pieces keep the speed the same on long and short sides.
            let count = 90
            let pieces = (0..<count).map { index in
                let start = Double(index) / Double(count)
                return (rim.trimmedPath(from: start, to: min(1, start + 1.3 / Double(count))), Spectrum.color(start - phase))
            }
            context.drawLayer { light in
                light.addFilter(.blur(radius: 5))
                light.opacity = 0.55
                for (path, color) in pieces { light.stroke(path, with: .color(color), lineWidth: lineWidth * 2) }
            }
            for (path, color) in pieces { context.stroke(path, with: .color(color), lineWidth: lineWidth) }
        }
        .padding(-room)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

extension View {
    /// Lights up the rim while an AI is working on what's inside.
    func aiRim(_ isWorking: Bool, cornerRadius: Double) -> some View {
        overlay {
            if isWorking {
                SpectrumClock { SpectrumRim(phase: $0, cornerRadius: cornerRadius) }.transition(.opacity)
            }
        }
        .animation(.easeOut(duration: 0.2), value: isWorking)
    }
}

/// Marks what an AI does. The colors only move while it's working.
struct AISymbol: View {
    var name = "sparkles"
    var isWorking = false

    var body: some View {
        if isWorking {
            SpectrumClock { Image(systemName: name).foregroundStyle(Spectrum.gradient($0)) }
        } else {
            Image(systemName: name).foregroundStyle(Spectrum.gradient(0))
        }
    }
}

/// A button that starts an AI. Its rainbow stands still, because nothing is working yet.
struct AIButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .fontWeight(.medium)
            .frame(maxWidth: .infinity, minHeight: 32)
            .background(.primary.opacity(configuration.isPressed ? 0.14 : 0.06), in: .rect(cornerRadius: 8, style: .continuous))
            .overlay { SpectrumRim(phase: 0, cornerRadius: 8, lineWidth: 1.5) }
            .contentShape(.rect)
            .scaleEffect(configuration.isPressed ? 0.98 : 1)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

/// Rows that are still on their way, with the rainbow passing through them.
struct AIPlaceholderRows: View {
    var body: some View {
        SpectrumClock { PlaceholderRows(phase: $0) }
            .accessibilityHidden(true)
    }
}

struct PlaceholderRows: View {
    let phase: Double

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ForEach([150.0, 110, 130], id: \.self) { width in
                HStack(spacing: 10) {
                    RoundedRectangle(cornerRadius: 5).frame(width: 18, height: 18)
                    RoundedRectangle(cornerRadius: 4).frame(width: width, height: 10)
                    Spacer()
                    RoundedRectangle(cornerRadius: 4).frame(width: 28, height: 10)
                }
            }
        }
        .foregroundStyle(Spectrum.gradient(phase))
        .opacity(0.35)
        .padding(.horizontal, 8)
        .padding(.vertical, 6)
    }
}
