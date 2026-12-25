import Foundation
import Testing
@testable import RimCore

private final class Log: @unchecked Sendable { var played: [FeelEngine.Output] = [] }

private func makeEngine() -> (FeelEngine, Log) {
    let log = Log()
    let layout = PadLayout(surface: CGSize(width: 122, height: 74), buttonCount: 5)
    let engine = FeelEngine(layout: layout) { log.played.append($0) }
    engine.configure(feel: .rising, steps: 20)
    return (engine, log)
}

@Test func `nothing happens without the key`() {
    let (engine, log) = makeEngine()
    for step in 0...100 { _ = engine.receive([Touch(id: 1, x: 0.97, y: Double(step) / 120)]) }
    #expect(log.played.isEmpty)
    #expect(engine.receive([]).level == 0.5)
}

@Test func `crossing the row ticks on each button and lifting runs the last`() {
    let (engine, log) = makeEngine()
    engine.setActive(true)
    for step in 0...100 { _ = engine.receive([Touch(id: 1, x: Double(step) / 101, y: 0.95)]) }
    let result = engine.receive([])
    #expect(log.played == Array(repeating: .tick(.four), count: 5) + [.bump])
    #expect(result.chosenButton == 4)
}

@Test func `sliding down off the row cancels`() {
    let (engine, log) = makeEngine()
    engine.setActive(true)
    _ = engine.receive([Touch(id: 1, x: 0.5, y: 0.95)])
    _ = engine.receive([Touch(id: 1, x: 0.5, y: 0.4)])
    #expect(engine.receive([]).chosenButton == nil)
    #expect(log.played == [.tick(.four)])
}

@Test func `a slide keeps its edge when the finger wanders`() {
    let (engine, _) = makeEngine()
    engine.setActive(true)
    _ = engine.receive([Touch(id: 1, x: 0.97, y: 0.3)])
    let result = engine.receive([Touch(id: 1, x: 0.6, y: 0.5)])
    #expect(result.zone == .right)
    #expect(result.level > 0.5)
}

@Test func `a second finger does not take over`() {
    let (engine, _) = makeEngine()
    engine.setActive(true)
    _ = engine.receive([Touch(id: 1, x: 0.97, y: 0.3)])
    let result = engine.receive([Touch(id: 2, x: 0.2, y: 0.9), Touch(id: 1, x: 0.97, y: 0.3)])
    #expect(result.finger?.id == 1)
    #expect(result.level == 0.5)
}
