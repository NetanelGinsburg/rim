import Foundation
import Testing
@testable import RimCore

@Test func `no pad starts with more than four buttons, and no fifth can be added`() {
    let standard = PadLibrary.standard
    #expect(([standard.everyday] + standard.pads).allSatisfy { $0.buttons.count <= Pad.maxButtons })
    var library = standard
    library["claude"]?.buttons.append(.screenshot)
    #expect(library["claude"]?.buttons.count == 4)
}

@Test func `a new app starts with the everyday pad and can then differ`() throws {
    var library = PadLibrary.standard
    let id = library.addPad(for: "org.blender", name: "Blender")
    #expect(library.pad(for: "org.blender").buttons == library.everyday.buttons)
    library[id]?.buttons.removeLast()
    #expect(library.pad(for: "org.blender").buttons.count == 3)
    #expect(library.everyday.buttons.count == 4)
    #expect(library.addPad(for: "org.blender", name: "Blender") == id)
}

@Test func `an app belongs to one pad only`() {
    var library = PadLibrary.standard
    library.move(app: "net.whatsapp.WhatsApp", to: "claude")
    #expect(library.pad(for: "net.whatsapp.WhatsApp").id == "claude")
    #expect(library["whatsapp"] == nil)
}

@Test func `pads survive being saved, and a broken file is set aside`() throws {
    let folder = FileManager.default.temporaryDirectory.appending(path: UUID().uuidString)
    defer { try? FileManager.default.removeItem(at: folder) }
    let file = PadFile(url: folder.appending(path: "pads.json"))
    #expect(file.load() == .standard)

    var library = PadLibrary.standard
    library.everyday.bottom = .off
    library.everyday.buttons[0] = Command("Notes", "note", .openApp(bundleID: "com.apple.Notes"))
    try file.save(library)
    #expect(file.load() == library)

    try Data("nonsense".utf8).write(to: folder.appending(path: "pads.json"))
    #expect(file.load() == .standard)
    #expect(try FileManager.default.contentsOfDirectory(atPath: folder.path).contains { $0.hasPrefix("pads-unreadable") })
}

@Test func `an edge set to nothing leaves the pointer free`() {
    var pad = Pad.everyday
    pad.left = .off
    let engine = PadEngine(surface: CGSize(width: 120, height: 75), pad: pad) { _ in }
    _ = engine.setHeld(true)
    _ = engine.receive([Touch(id: 1, x: 0.02, y: 0.5)])
    #expect(!engine.ownsFinger)
}

@Test func `shortcuts read like Mac menus`() {
    #expect(KeyStroke(.t, [.command, .shift]).label == "⇧⌘T")
    #expect(KeyStroke(.tab, .control).label == "⌃Tab")
    #expect(KeyStroke(.a).typedText == "a")
    #expect(KeyStroke(.up).typedText == nil)
    #expect(KeyStroke(.a, .command).typedText == nil)
}

@Test func `an update improves untouched pads and leaves edited ones alone`() throws {
    var library = PadLibrary(everyday: .everyday, pads: PadLibrary.version3)
    library["claude"]?.buttons[1] = Command("Approve.", "command", .key(.returnKey, .command))
    let mine = library["claude"]
    library["bambu-studio"]?.apps.append("com.example.slicer")
    library.updateUntouchedPads()
    #expect(library["browser"] == .browser)
    #expect(library["claude"] == mine)
    #expect(library["bambu-studio"]?.buttons == Pad.bambuStudio.buttons)
    #expect(library["bambu-studio"]?.apps.count == 2)
    let once = library
    library.updateUntouchedPads()
    #expect(library == once)
}

@Test func `pads saved by an older version are updated when they are opened`() throws {
    let url = FileManager.default.temporaryDirectory.appending(path: "\(UUID().uuidString).json")
    defer { try? FileManager.default.removeItem(at: url) }
    let file = PadFile(url: url)
    try file.save(PadLibrary(everyday: .everyday, pads: PadLibrary.version3))
    // Pads that came later, such as Spotify, are not added to a library someone already has.
    let old = Set(PadLibrary.version3.map(\.id))
    #expect(file.load() == PadLibrary(everyday: .everyday, pads: PadLibrary.standard.pads.filter { old.contains($0.id) }))
}

/// A library saved before Rim noted which starting pads it had offered.
private func olderFile(_ library: PadLibrary) throws -> Data {
    var json = try #require(JSONSerialization.jsonObject(with: JSONEncoder().encode(library)) as? [String: Any])
    json["defaults"] = nil
    return try JSONSerialization.data(withJSONObject: json)
}

@Test func `an untouched everyday pad gets the video edge, an edited one stays`() throws {
    var library = PadLibrary.standard
    library.everyday.bottom = .apps
    var old = try JSONDecoder().decode(PadLibrary.self, from: olderFile(library))
    old.updateUntouchedPads()
    #expect(old.everyday.bottom == .video)

    library.everyday.buttons.removeLast()
    var edited = try JSONDecoder().decode(PadLibrary.self, from: olderFile(library))
    edited.updateUntouchedPads()
    #expect(edited.everyday.bottom == .apps)
}

@Test func `browsers get the video edge, Claude keeps its chats`() throws {
    var library = PadLibrary.standard
    let index = try #require(library.pads.firstIndex { $0.id == "browser" })
    library.pads[index].bottom = .tabs
    library.pads[index].apps.append("org.mozilla.firefox")
    var old = try JSONDecoder().decode(PadLibrary.self, from: olderFile(library))
    old.updateUntouchedPads()
    #expect(old.pad(for: "org.mozilla.firefox").bottom == .video)
    #expect(old.pad(for: "com.anthropic.claudefordesktop").bottom == .chats)
}

@Test func `choosing to switch apps again stays chosen`() throws {
    var library = PadLibrary.standard
    library.everyday.bottom = .apps
    var saved = try JSONDecoder().decode(PadLibrary.self, from: JSONEncoder().encode(library))
    saved.updateUntouchedPads()
    #expect(saved.everyday.bottom == .apps)
}
