import Foundation
import Testing
@testable import RimCore

private final class Log: @unchecked Sendable {
    var played: [PadEngine.Output] = []
    var actions: [Action] { played.compactMap { if case .run(let action) = $0 { action } else { nil } } }
}

private func makeEngine(_ pad: Pad = .everyday, held: Bool = true) -> (PadEngine, Log) {
    let log = Log()
    let engine = PadEngine(surface: CGSize(width: 120, height: 75), pad: pad) { log.played.append($0) }
    if held { _ = engine.setHeld(true) }
    return (engine, log)
}

/// Positions in millimetres from the bottom left.
private func touch(_ x: Double, _ y: Double, id: Int32 = 1) -> Touch { Touch(id: id, x: x / 120, y: y / 75) }

private func slide(_ engine: PadEngine, from: (Double, Double), to: (Double, Double), lift: Bool = true) {
    for step in 0...100 {
        let part = Double(step) / 100
        _ = engine.receive([touch(from.0 + (to.0 - from.0) * part, from.1 + (to.1 - from.1) * part)])
    }
    if lift { _ = engine.receive([]) }
}

@Test func `without the key the trackpad is left alone`() {
    let (engine, log) = makeEngine(held: false)
    slide(engine, from: (3, 10), to: (3, 60))
    #expect(log.played.isEmpty)
    #expect(!engine.ownsFinger)
}

@Test func `sliding down the left edge undoes, sliding up redoes`() {
    let (engine, log) = makeEngine()
    slide(engine, from: (3, 40), to: (3, 40 - 12.1))
    slide(engine, from: (3, 20), to: (3, 26.1))
    let undo = Action.key(.z, .command), redo = Action.key(.z, [.command, .shift])
    #expect(log.actions == [undo, undo, redo])
}

@Test func `a very fast slide does not lose steps`() {
    let (engine, log) = makeEngine()
    _ = engine.receive([touch(3, 50)])
    _ = engine.receive([touch(3, 25.9)])
    #expect(log.actions.count == 4)
}

@Test func `each app gets its own pad and others get the everyday one`() {
    let library = PadLibrary.standard
    #expect(library.pad(for: "com.google.Chrome").name == "Browser")
    #expect(library.pad(for: "com.anthropic.claudefordesktop").name == "Claude")
    #expect(library.pad(for: "com.bambulab.bambu-studio").name == "Bambu Studio")
    #expect(library.pad(for: "net.whatsapp.WhatsApp").name == "WhatsApp")
    #expect(library.pad(for: "com.spotify.client").name == "Spotify")
    #expect(library.pad(for: "com.apple.finder").name == "Everyday")
    #expect(library.pad(for: nil).name == "Everyday")
}

@Test(arguments: [Pad.everyday, .browser, .claude, .bambuStudio, .whatsApp, .spotify])
func `every button can be reached and runs when lifted`(pad: Pad) {
    let (engine, log) = makeEngine(pad)
    for index in pad.buttons.indices {
        _ = engine.receive([touch((Double(index) + 0.5) * 120 / Double(pad.buttons.count), 70)])
        _ = engine.receive([])
    }
    #expect(log.actions == pad.buttons.map(\.action))
}

@Test func `a tap on a button vibrates once, and sliding on ticks softly`() {
    let (engine, log) = makeEngine()
    let actions = Pad.everyday.buttons.map(\.action)
    _ = engine.receive([touch(15, 70)])
    _ = engine.receive([touch(15.4, 70)])
    _ = engine.receive([])
    #expect(log.played == [.tick(.six), .run(actions[0])])
    log.played = []
    _ = engine.receive([touch(15, 70)])
    _ = engine.receive([touch(45, 70)])
    _ = engine.receive([])
    #expect(log.played == [.tick(.six), .tick(.four), .run(actions[1])])
}

@Test func `sliding down off the buttons cancels`() {
    let (engine, log) = makeEngine()
    slide(engine, from: (60, 70), to: (60, 30))
    #expect(log.actions.isEmpty)
}

@Test func `two fingers belong to the Mac`() {
    let (engine, log) = makeEngine()
    _ = engine.receive([touch(3, 50)])
    _ = engine.receive([touch(3, 49), touch(30, 49, id: 2)])
    #expect(!engine.ownsFinger)
    _ = engine.receive([touch(3, 10), touch(30, 10, id: 2)])
    #expect(log.actions.isEmpty)
}

@Test func `a finger already down when the key is pressed is ignored until it lifts`() {
    let (engine, log) = makeEngine(held: false)
    _ = engine.receive([touch(3, 60)])
    _ = engine.setHeld(true)
    slide(engine, from: (3, 60), to: (3, 20))
    #expect(log.actions.isEmpty)
    slide(engine, from: (3, 60), to: (3, 20))
    #expect(!log.actions.isEmpty)
}

@Test func `the middle leaves the pointer free`() {
    let (engine, log) = makeEngine()
    slide(engine, from: (60, 40), to: (5, 40), lift: false)
    #expect(!engine.ownsFinger)
    #expect(log.played.isEmpty)
}

@Test func `apps switch only on lift, and releasing the key cancels`() {
    let (engine, log) = makeEngine(.bambuStudio)
    slide(engine, from: (40, 4), to: (58.5, 4))
    #expect(log.played.filter { $0 == .appStep(1) }.count == 2)
    #expect(log.played.last == .chooseApp)

    let (other, otherLog) = makeEngine(.bambuStudio)
    slide(other, from: (40, 4), to: (58.5, 4), lift: false)
    _ = other.setHeld(false)
    _ = other.receive([])
    #expect(otherLog.played.last == .cancelApp)
}

@Test func `a new app's pad waits for the next finger`() {
    let (engine, _) = makeEngine()
    _ = engine.receive([touch(3, 40)])
    #expect(engine.use(.claude).pad == .everyday)
    _ = engine.receive([])
    #expect(engine.receive([touch(3, 40)]).pad == .claude)
}

@Test func `a wider edge catches a finger the standard one misses`() {
    let (engine, _) = makeEngine()
    _ = engine.receive([touch(14, 40)])
    #expect(!engine.ownsFinger)
    _ = engine.receive([])
    engine.setEdge(16)
    _ = engine.receive([touch(14, 40)])
    #expect(engine.ownsFinger)
}

@Test func `every vibration setting is weaker than the next`() {
    #expect(HapticStrength.off.adjust(.six) == nil)
    #expect(HapticStrength.light.adjust(.six) == .three)
    #expect(HapticStrength.medium.adjust(.six) == .four)
    #expect(HapticStrength.strong.adjust(.six) == .six)
}

@Test(arguments: zip(SlideSpeed.allCases, [2, 4, 6]))
func `a faster slide needs less movement for each step`(speed: SlideSpeed, steps: Int) {
    let (engine, log) = makeEngine()
    engine.setSpeed(speed)
    slide(engine, from: (3, 50), to: (3, 25.9))
    #expect(log.actions.count == steps)
}
