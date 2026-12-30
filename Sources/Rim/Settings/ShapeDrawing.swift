import RimCore
import SwiftUI

/// A line on the trackpad, where up is positive, drawn on the screen.
struct ShapePath: Shape {
    let points: [CGPoint]
    /// The size the points were measured on.
    let area: CGSize

    nonisolated func path(in rect: CGRect) -> Path {
        let scale = min(rect.width / area.width, rect.height / area.height)
        return Path { path in
            path.addLines(points.map { CGPoint(x: rect.minX + $0.x * scale, y: rect.maxY - $0.y * scale) })
        }
    }
}

/// The small picture of a saved shape.
struct ShapeGlyph: View {
    let shape: DrawnShape
    var lineWidth = 2.0

    var body: some View {
        ShapePath(points: (shape.examples.first ?? []).map { CGPoint(x: $0.x + 0.5, y: $0.y + 0.5) }, area: CGSize(width: 1, height: 1))
            .stroke(style: .init(lineWidth: lineWidth, lineCap: .round, lineJoin: .round))
            .accessibilityHidden(true)
    }
}
