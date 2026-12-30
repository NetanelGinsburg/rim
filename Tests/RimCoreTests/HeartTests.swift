import CoreGraphics
import Foundation
import Testing
@testable import RimCore

/// One person's way of drawing a heart. Everybody's differs in the depth of the notch, the width, and how round the sides are.
struct HeartStyle {
    var notch, width, bulge, shoulder, lean, uneven: Double

    init(_ hand: inout Hand) {
        notch = .random(in: 0.12...0.6, using: &hand)
        width = .random(in: 0.38...0.68, using: &hand)
        bulge = .random(in: 0.0...0.6, using: &hand)
        shoulder = .random(in: 0.62...0.85, using: &hand)
        lean = .random(in: -0.12...0.12, using: &hand)
        uneven = .random(in: 0.85...1.15, using: &hand)
    }

    /// Drawn once: the ends miss each other or cross, and nothing is quite where it was last time.
    func draw(_ hand: inout Hand) -> [CGPoint] {
        func near(_ value: Double, _ by: Double = 0.05) -> Double { value + .random(in: -by...by, using: &hand) }
        func half(_ side: Double) -> [CGPoint] {
            let top = CGPoint(x: 0, y: 1 - near(notch)), edge = CGPoint(x: side * near(width), y: near(shoulder)), tip = CGPoint(x: near(lean), y: near(0, 0.03))
            let first = bezier(top, CGPoint(x: side * width * 0.15, y: 1.12), CGPoint(x: edge.x, y: 1.15), edge)
            let second = bezier(edge, CGPoint(x: edge.x, y: edge.y - 0.1 - 0.3 * bulge), CGPoint(x: side * width * (0.25 + bulge * 0.7), y: 0.25), tip)
            return first + second.dropFirst()
        }
        let left = half(-1), right = half(uneven)
        var points = left + right.reversed().dropFirst()
        if Int.random(in: 0..<4, using: &hand) == 0 { points = right.reversed() + left.dropFirst() } // starts at the tip
        let missed = Int.random(in: 0...7, using: &hand)
        if Bool.random(using: &hand) { points.removeLast(missed) } else { points += points[1...(missed + 1)].map { CGPoint(x: $0.x, y: $0.y - 0.04) } }
        if Bool.random(using: &hand) { points = points.map { CGPoint(x: -$0.x, y: $0.y) } }
        let size = Double.random(in: 16...40, using: &hand), tilt = near(0, 0.15), phase = near(3, 3)
        return points.enumerated().map { index, point in
            let x = point.x + sin(Double(index) * 0.3 + phase) * 0.02, y = point.y + cos(Double(index) * 0.23 + phase) * 0.02
            return CGPoint(x: 60 + size * (x * cos(tilt) - y * sin(tilt)), y: 20 + size * (x * sin(tilt) + y * cos(tilt)))
        }
    }

    private func bezier(_ a: CGPoint, _ b: CGPoint, _ c: CGPoint, _ d: CGPoint) -> [CGPoint] {
        (0...20).map { step in
            let t = Double(step) / 20, u = 1 - t
            func at(_ p: KeyPath<CGPoint, CGFloat>) -> Double {
                u * u * u * a[keyPath: p] + 3 * u * u * t * b[keyPath: p] + 3 * u * t * t * c[keyPath: p] + t * t * t * d[keyPath: p]
            }
            return CGPoint(x: at(\.x), y: at(\.y))
        }
    }
}

@Test func `measure`() {
    var hand = Hand(state: 11), why: [String: Int] = [:], distances: [Double] = []
    let circle = ShapeMatcher.normalize((0...60).map { CGPoint(x: cos(Double($0) / 60 * 2 * .pi), y: sin(Double($0) / 60 * 2 * .pi)) })!
    for _ in 0..<100 {
        let style = HeartStyle(&hand)
        for _ in 0..<5 {
            let raw = style.draw(&hand), d = ShapeMatcher.normalize(raw)!
            let match = ShapeMatcher.match(raw, among: DrawnShape.standard)
            let dist = ShapeMatcher.distance(d, DrawnShape.standard[0].examples[0]); distances.append(dist)
            let others = DrawnShape.standard.dropFirst().flatMap(\.examples).map { ShapeMatcher.distance(d, $0) }.min()!
            let reason = match?.id ?? (dist >= ShapeMatcher.limit ? "far" : ShapeMatcher.distance(d, circle) < dist ? "circle" : others < dist ? "other" : "tie")
            why[reason + (ShapeMatcher.isClosed(d) ? "" : " open"), default: 0] += 1
        }
    }
    distances.sort()
    print("MEASURE", why.sorted { $0.value > $1.value }, "median", distances[250], "p90", distances[450])
}
