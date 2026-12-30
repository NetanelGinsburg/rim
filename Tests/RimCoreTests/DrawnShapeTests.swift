import CoreGraphics
import Foundation
import Testing
@testable import RimCore

/// The same shaky hand every time.
struct Hand: RandomNumberGenerator {
    var state: UInt64
    mutating func next() -> UInt64 {
        state = state &* 6364136223846793005 &+ 1442695040888963407
        return state ^ (state >> 31)
    }
}

/// Draws an example the way a finger would: smoothed corners, wobble, tilt, stretch, and another start or direction.
func byHand(_ example: [CGPoint], _ hand: inout Hand, wobble: Double = 0.03) -> [CGPoint] {
    var points = example
    if ShapeMatcher.isClosed(points) {
        let start = Int.random(in: 0..<points.count, using: &hand)
        points = Array(points[start...] + points[..<start])
        points.removeLast(Int.random(in: 0...3, using: &hand))
    }
    if Bool.random(using: &hand) { points.reverse() }
    let tilt = Double.random(in: -0.2...0.2, using: &hand), stretch = Double.random(in: 0.82...1.2, using: &hand)
    let phase = Double.random(in: 0...6, using: &hand), size = Double.random(in: 18...45, using: &hand)
    let smooth = points.indices.map { index in
        let near = points[max(0, index - 1)...min(points.count - 1, index + 1)]
        return CGPoint(x: near.map(\.x).reduce(0, +) / Double(near.count), y: near.map(\.y).reduce(0, +) / Double(near.count))
    }
    return smooth.enumerated().map { index, point in
        let x = point.x * stretch + sin(Double(index) * 0.3 + phase) * wobble, y = point.y + cos(Double(index) * 0.23 + phase) * wobble
        return CGPoint(x: 60 + size * (x * cos(tilt) - y * sin(tilt)), y: 40 + size * (x * sin(tilt) + y * cos(tilt)))
    }
}

@Test func `shaky drawings are recognized and never mistaken for another shape`() {
    var hand = Hand(state: 7), right = 0, wrong: [String] = []
    for shape in DrawnShape.standard {
        for round in 0..<200 {
            let match = ShapeMatcher.match(byHand(shape.examples[round % shape.examples.count], &hand), among: DrawnShape.standard)
            if match == shape { right += 1 } else if let match { wrong.append("\(shape.name) as \(match.name)") }
        }
    }
    #expect(right > 760, "\(right) of 800")
    #expect(wrong.count <= 4, "\(wrong)")
}

@Test func `ordinary pointer movements are no shape`() {
    func line(_ point: (Double) -> (Double, Double)) -> [CGPoint] {
        (0...40).map { let p = point(Double($0) / 40); return CGPoint(x: 40 + p.0, y: 30 + p.1) }
    }
    let movements = [
        line { ($0 * 50, 0) }, line { ($0 * 40, $0 * 25) }, line { (0, -$0 * 30) }, line { ($0 * 40, sin($0 * 3) * 12) },
        line { (sin($0 * 6.3) * 25, $0 * 6) }, line { ($0 * 30, $0 < 0.5 ? $0 * 30 : 30 - $0 * 30) }, line { (cos($0 * 3.1) * 20, sin($0 * 3.1) * 20) },
        line { ($0 * 4, $0 * 3) },
    ]
    for movement in movements { #expect(ShapeMatcher.match(movement, among: DrawnShape.standard) == nil) }
}

@Test func `a taught shape is recognized next to the standard ones`() {
    var hand = Hand(state: 3)
    let spiral = (0...60).map { step in
        let t = Double(step) / 60 * 12
        return CGPoint(x: cos(t) * t, y: sin(t) * t)
    }
    let perfect = ShapeMatcher.normalize(spiral)!
    let taught = DrawnShape(name: "Spiral", drawings: (0..<3).map { _ in byHand(perfect, &hand, wobble: 0.02) }, command: .record)
    let all = DrawnShape.standard + [taught]
    let right = (0..<100).count { _ in ShapeMatcher.match(byHand(perfect, &hand, wobble: 0.02), among: all) == taught }
    #expect(right >= 90, "\(right) of 100")
}

private final class Log: @unchecked Sendable { var played: [PadEngine.Output] = [] }

private func draw(_ points: [CGPoint], on engine: PadEngine, lift: Bool = true) {
    for point in points { _ = engine.receive([Touch(id: 1, x: point.x / 120, y: point.y / 75)]) }
    if lift { _ = engine.receive([]) }
}

private func makeEngine(_ shapes: [DrawnShape], isTeaching: Bool = false) -> (PadEngine, Log) {
    let log = Log()
    let engine = PadEngine(surface: CGSize(width: 120, height: 75), pad: .everyday) { log.played.append($0) }
    engine.use(shapes, isTeaching: isTeaching)
    _ = engine.setHeld(true)
    return (engine, log)
}

private let square = [(40, 50), (40, 48), (40, 30), (62, 30), (62, 50), (41, 50)].map { CGPoint(x: Double($0.0), y: Double($0.1)) }

@Test func `drawing a square runs its command once, on lifting`() {
    let (engine, log) = makeEngine(DrawnShape.standard)
    draw(square, on: engine, lift: false)
    #expect(engine.ownsFinger)
    #expect(!log.played.contains { if case .run = $0 { true } else { false } })
    _ = engine.receive([])
    #expect(log.played.filter { if case .run = $0 { true } else { false } } == [.run(Command.screenshot.action)])
    #expect(engine.snapshot.drawing == .ran(DrawnShape.standard[1]))
    #expect(!engine.ownsFinger)
}

@Test func `the middle stays a normal trackpad for taps, clicks and when every shape is off`() {
    let off = DrawnShape.standard.map { var shape = $0; shape.isOn = false; return shape }
    let (quiet, quietLog) = makeEngine(off)
    draw(square, on: quiet, lift: false)
    #expect(!quiet.ownsFinger && quietLog.played.isEmpty)

    let (engine, log) = makeEngine(DrawnShape.standard)
    draw([square[0], CGPoint(x: 41, y: 50)], on: engine, lift: false)
    #expect(!engine.ownsFinger)
    engine.click()
    draw(square, on: engine)
    #expect(log.played.isEmpty)
}

@Test func `letting go of the key or adding a finger cancels a drawing`() {
    let (engine, log) = makeEngine(DrawnShape.standard)
    draw(square, on: engine, lift: false)
    _ = engine.setHeld(false)
    _ = engine.receive([])
    _ = engine.setHeld(true)
    draw(square, on: engine, lift: false)
    _ = engine.receive([Touch(id: 1, x: 0.5, y: 0.5), Touch(id: 2, x: 0.7, y: 0.5)])
    _ = engine.receive([])
    #expect(!log.played.contains { if case .run = $0 { true } else { false } })
}

@Test func `teaching passes the drawing on and runs nothing`() {
    let (engine, log) = makeEngine(DrawnShape.standard, isTeaching: true)
    draw(square, on: engine)
    #expect(log.played.contains { if case .drew = $0 { true } else { false } })
    #expect(!log.played.contains { if case .run = $0 { true } else { false } })
}

@Test func `pads saved before shapes existed still open, and shapes survive saving`() throws {
    var object = try JSONSerialization.jsonObject(with: JSONEncoder().encode(PadLibrary.standard)) as! [String: Any]
    object["shapes"] = nil
    let old = try JSONDecoder().decode(PadLibrary.self, from: JSONSerialization.data(withJSONObject: object))
    #expect(old == .standard)
    #expect(try JSONDecoder().decode(PadLibrary.self, from: JSONEncoder().encode(PadLibrary.standard)) == .standard)
}
