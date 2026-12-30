import CoreGraphics
import Foundation

/// A shape that runs a command when it is drawn in the middle of the trackpad.
public struct DrawnShape: Hashable, Codable, Sendable, Identifiable {
    /// What the user draws when teaching a new shape.
    public static let examplesNeeded = 3

    public let id: String
    public var name: String
    /// Drawings of it, the same size and centred. Up is positive, as on the trackpad.
    public var examples: [[CGPoint]]
    public var command: Command
    public var isOn = true

    public init(id: String = UUID().uuidString, name: String, drawings: [[CGPoint]], command: Command) {
        self.id = id
        self.name = name
        examples = drawings.compactMap(ShapeMatcher.normalize)
        self.command = command
    }
}

/// Compares a drawing with the shapes. It doesn't matter where on a closed shape the finger starts, or which way it goes round.
public enum ShapeMatcher {
    static let pointCount = 48
    /// How much the direction of the line counts, next to where it is. This tells corners from curves.
    private static let directionWeight = 0.22
    /// The average difference between two drawings at which they are no longer the same shape.
    static let limit = 0.16
    /// Smaller drawings are too rough to tell apart.
    public static let smallest = 10.0 // millimetres

    public static func match(_ drawing: [CGPoint], among shapes: [DrawnShape]) -> DrawnShape? {
        guard size(of: drawing) >= smallest, let drawing = normalize(drawing) else { return nil }
        let ranked = shapes.map { shape in (shape, shape.examples.map { distance(drawing, $0) }.min() ?? .infinity) }
            .sorted { $0.1 < $1.1 }
        guard let best = ranked.first, best.1 < limit else { return nil }
        // A circle is close to several shapes. Unless the user taught one, it is none of them.
        if distance(drawing, circle) < best.1, !best.0.examples.contains(where: { distance($0, circle) < limit * 0.6 }) { return nil }
        // Two shapes that fit equally well: better to do nothing than the wrong thing.
        if ranked.count > 1, ranked[1].1 - best.1 < 0.008 { return nil }
        return best.0
    }

    /// Whether two drawings could be the same shape. Looser than a match, because nobody draws the same thing twice.
    public static func isAlike(_ first: [CGPoint], _ second: [CGPoint]) -> Bool {
        guard let first = normalize(first), let second = normalize(second) else { return false }
        return distance(second, first) < limit * 1.4
    }

    private static let circle = normalize((0...60).map { CGPoint(x: cos(Double($0) / 60 * 2 * .pi), y: sin(Double($0) / 60 * 2 * .pi)) })!

    /// A wide square is still a square: fills the same space, unless the drawing is really long and thin.
    private static func fit(_ points: [CGPoint]) -> [CGPoint] {
        let bounds = bounds(of: points), size = max(bounds.width, bounds.height)
        let width = max(bounds.width, size * 0.5), height = max(bounds.height, size * 0.5)
        return points.map { CGPoint(x: ($0.x - bounds.midX) / width, y: ($0.y - bounds.midY) / height) }
    }

    public static func size(of drawing: [CGPoint]) -> Double {
        let bounds = bounds(of: drawing)
        return max(bounds.width, bounds.height)
    }

    /// Evenly spaced points, centred, one unit large.
    static func normalize(_ drawing: [CGPoint]) -> [CGPoint]? {
        let points = resample(drawing)
        let size = size(of: points)
        guard points.count == pointCount, size > 0 else { return nil }
        let bounds = bounds(of: points)
        return points.map { point in
            // Three decimals are a tenth of a millimetre, and keep the saved file small.
            CGPoint(x: ((point.x - bounds.midX) / size * 1000).rounded() / 1000, y: ((point.y - bounds.midY) / size * 1000).rounded() / 1000)
        }
    }

    private static func bounds(of points: [CGPoint]) -> CGRect {
        guard let first = points.first else { return .zero }
        return points.dropFirst().reduce(CGRect(origin: first, size: .zero)) { $0.union(CGRect(origin: $1, size: .zero)) }
    }

    private static func resample(_ points: [CGPoint]) -> [CGPoint] {
        let lengths = zip(points, points.dropFirst()).map { hypot($1.x - $0.x, $1.y - $0.y) }
        let total = lengths.reduce(0, +)
        guard total > 0 else { return [] }
        let gap = total / Double(pointCount - 1)
        var result = [points[0]], walked = 0.0
        for (index, length) in lengths.enumerated() where length > 0 {
            while result.count < pointCount - 1, Double(result.count) * gap <= walked + length {
                let part = (Double(result.count) * gap - walked) / length
                let from = points[index], to = points[index + 1]
                result.append(CGPoint(x: from.x + (to.x - from.x) * part, y: from.y + (to.y - from.y) * part))
            }
            walked += length
        }
        while result.count < pointCount { result.append(points[points.count - 1]) }
        return result
    }

    static func isClosed(_ points: [CGPoint]) -> Bool {
        hypot(points[0].x - points[points.count - 1].x, points[0].y - points[points.count - 1].y) < 0.4
    }

    /// Which way the line goes at each point, as an arrow of length one.
    private static func directions(of points: [CGPoint], isClosed: Bool) -> [CGPoint] {
        points.indices.map { index in
            let before = isClosed ? (index + points.count - 1) % points.count : max(0, index - 1)
            let after = isClosed ? (index + 1) % points.count : min(points.count - 1, index + 1)
            let x = points[after].x - points[before].x, y = points[after].y - points[before].y, length = max(hypot(x, y), 0.0001)
            return CGPoint(x: x / length, y: y / length)
        }
    }

    /// Both drawings must be normalized.
    static func distance(_ drawing: [CGPoint], _ example: [CGPoint]) -> Double {
        let canTurn = isClosed(drawing) && isClosed(example)
        let example = fit(example), exampleDirections = directions(of: example, isClosed: canTurn)
        var best = Double.infinity
        // Nobody draws perfectly straight, so a little tilt is free.
        for angle in [-0.2, -0.1, 0, 0.1, 0.2] {
            let turned = fit(drawing.map { CGPoint(x: $0.x * cos(angle) - $0.y * sin(angle), y: $0.x * sin(angle) + $0.y * cos(angle)) })
            for path in [turned, turned.reversed()] {
                let pathDirections = directions(of: path, isClosed: canTurn)
                for start in stride(from: 0, to: canTurn ? pointCount : 1, by: 1) {
                    var sum = 0.0
                    for index in 0..<pointCount {
                        let point = path[(index + start) % pointCount]
                        sum += hypot(point.x - example[index].x, point.y - example[index].y)
                        let direction = pathDirections[(index + start) % pointCount]
                        sum += directionWeight * hypot(direction.x - exampleDirections[index].x, direction.y - exampleDirections[index].y)
                        if sum >= best { break }
                    }
                    best = min(best, sum)
                }
            }
        }
        return best / Double(pointCount)
    }
}

extension DrawnShape {
    private static func corners(_ points: [(Double, Double)]) -> [CGPoint] { points.map { CGPoint(x: $0.0, y: $0.1) } }

    /// People draw hearts in very different ways: a deep or a barely visible dip, narrow or wide, round or straight sides.
    private static var handDrawnHearts: [[CGPoint]] {
        [0.18, 0.35, 0.52].flatMap { dip in
            [0.42, 0.6].flatMap { width in
                [0.05, 0.5].map { roundness in heart(dip: dip, width: width, roundness: roundness) }
            }
        }
    }

    /// One heart, one unit high, from the dip down to the tip and back up.
    private static func heart(dip: Double, width: Double, roundness: Double) -> [CGPoint] {
        func bezier(_ a: (Double, Double), _ b: (Double, Double), _ c: (Double, Double), _ d: (Double, Double)) -> [CGPoint] {
            (0...20).map { step in
                let t = Double(step) / 20, u = 1 - t
                let (p, q, r, s) = (u * u * u, 3 * u * u * t, 3 * u * t * t, t * t * t)
                return CGPoint(
                    x: p * a.0 + q * b.0 + r * c.0 + s * d.0, y: p * a.1 + q * b.1 + r * c.1 + s * d.1)
            }
        }
        let shoulder = 0.74
        let left = bezier((0, 1 - dip), (-width * 0.15, 1.12), (-width, 1.15), (-width, shoulder))
            + bezier(
                (-width, shoulder), (-width, shoulder - 0.1 - 0.3 * roundness),
                (-width * (0.25 + roundness * 0.7), 0.25), (0, 0))
        return left + left.reversed().map { CGPoint(x: -$0.x, y: $0.y) }
    }

    private static func curve(_ range: ClosedRange<Double>, _ point: (Double) -> (Double, Double)) -> [CGPoint] {
        corners((0...60).map { point(range.lowerBound + (range.upperBound - range.lowerBound) * Double($0) / 60) })
    }

    /// Like the top-row keys, nothing here has a key of its own on a MacBook.
    public static let standard: [DrawnShape] = [
        DrawnShape(
            id: "heart", name: "Heart",
            drawings: [curve(0...(2 * .pi)) { t in
                (16 * pow(sin(t), 3), 13 * cos(t) - 5 * cos(2 * t) - 2 * cos(3 * t) - cos(4 * t))
            }] + handDrawnHearts,
            command: .typing("❤️")),
        DrawnShape(
            id: "square", name: "Square",
            drawings: [
                corners([(0, 1), (1, 1), (1, 0), (0, 0), (0, 1)]),
                corners([(0, 0.8), (1.2, 0.8), (1.2, 0), (0, 0), (0, 0.8)]),
            ],
            command: .screenshot),
        DrawnShape(
            id: "triangle", name: "Triangle",
            drawings: [
                corners([(0, 0), (0.5, 0.9), (1, 0), (0, 0)]),
                corners([(0, 0), (0, 1), (0.9, 0.5), (0, 0)]),
            ],
            command: .record),
        DrawnShape(
            id: "z", name: "Z", drawings: [corners([(0, 1), (0.85, 1), (0, 0), (0.85, 0)])], command: .sleepDisplay),
    ]
}
