import AppKit
import SwiftUI

extension Color {
    /// The blue of the logo and the website. For fills with white on top.
    nonisolated static let rim = Color(red: 22 / 255, green: 104 / 255, blue: 242 / 255)

    /// The same blue for text and thin lines, lighter in dark mode so it stays readable.
    nonisolated static let rimText = Color(nsColor: NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
            ? NSColor(srgbRed: 107 / 255, green: 163 / 255, blue: 1, alpha: 1)
            : NSColor(srgbRed: 22 / 255, green: 104 / 255, blue: 242 / 255, alpha: 1)
    })
}

/// Says that trying things in this window is safe. Without it, people don't dare to.
struct PracticeBanner: View {
    let text: String

    var body: some View {
        HStack(spacing: 16) {
            Image(systemName: "hand.draw.fill").font(.system(size: 30)).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text("Practice here. Nothing runs for real.").font(.title2.weight(.semibold))
                Text(text).font(.title3)
            }
            .fixedSize(horizontal: false, vertical: true)
        }
        .foregroundStyle(.white)
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color.rim, in: .rect(cornerRadius: 12, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}
