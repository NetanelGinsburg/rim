import Testing
@testable import RimCore

private func key(_ label: String) -> KeyStroke { KeyStroke(label: label)! }
private func read(_ markdown: String) -> [String] { ShortcutList.pairs(in: markdown).map { "\($0.0)=\($0.1.label)" } }
private func options(_ found: [FoundShortcut], picks: [(name: String, why: String)] = [], pad: Pad = .everyday) -> ControlOptions {
    ControlOptions(found, picks: picks, pages: 5, pad: pad, symbol: { _ in "command" })
}

@Test(arguments: [
    ("| Upload | `Cmd` + `U` | `Ctrl` + `U` |", ["Upload=⌘U"]), ("| G | Move |", ["Move=G"]),
    ("Command+R\n\nVerify\n\nCommand+U\n\nUpload Sketch", ["Verify=⌘R", "Upload Sketch=⌘U"]),
    ("Verify\nCommand+R\nUpload\nCommand+U", ["Verify=⌘R", "Upload=⌘U"]),
    ("- **Upload**: Cmd+U", ["Upload=⌘U"]), ("⌘U – Upload", ["Upload=⌘U"]), ("Upload (⌘U)", ["Upload=⌘U"]), ("Loop cut Ctrl + R", ["Loop cut=⌃R"]),
    ("| Move line down/up | ⌥↓ / ⌥↑ |", ["Move line down=⌥↓", "Move line up=⌥↑"]),
    ("| Draw Wires Starts a schematic wire. The slash key switches it. | W |", ["Draw Wires=W"]),
    ("| Action | Windows | Mac |\n| --- | --- | --- |\n| Wire | Ctrl+1 | Cmd+1 |", ["Wire=⌘1"]),
    ("| Zen mode | ⌘K Z |\nX C V B N M , . / Shift\nA long story about the app and Cmd+U for you and everyone else who likes to read about it.", []),
])
func `shortcuts are read from every kind of list`(markdown: String, expected: [String]) { #expect(read(markdown) == expected) }

@Test func `the shortcuts on most pages come first, and the Mac's keys win`() {
    let page = WebNotes.Page(title: "", markdown: "Verify: Cmd+R\nUpload: Cmd+U")
    let windows = WebNotes.Page(title: "", markdown: "Upload sketch: Ctrl+U\nMonitor: Ctrl+M")
    let found = ShortcutList.read([windows, page, .init(title: "", markdown: "Upload: ⌘U")])
    #expect(found.map(\.name) == ["Upload", "Monitor", "Verify"])
    #expect(found.map(\.pages) == [2, 1, 1])
}

@Test func `the app's own menus correct the websites`() {
    let web = [FoundShortcut("Upload", key("⌃U"), pages: 4), FoundShortcut("Old name", key("⌘R"), pages: 3), FoundShortcut("Grab", key("G"), pages: 2)]
    let found = ShortcutList.merge(web, menu: [Command("Upload", "", .key(.u, .command)), Command("Verify", "", .key(.r, .command))])
    #expect(found.map(\.name) == ["Upload", "Verify", "Grab"])
    #expect(found.map(\.stroke) == [key("⌘U"), key("⌘R"), key("G")])
    #expect(found.map(\.isInMenu) == [true, true, false])
}

@Test func `every app's basics and risky commands are not offered`() {
    let names = [("Copy", "⌘C"), ("Save as", "⇧⌘S"), ("Prefernces", "⌘,"), ("Delete everything", "⌘D"), ("Finish", "⌘Q"), ("Volume up", "⌘↑"), ("Upload", "⌘U"), ("Copy link", "⇧⌘C")]
    let result = options(names.map { FoundShortcut($0.0, key($0.1), pages: 5) })
    #expect(result.buttons.dropLast(4).map(\.command.title) == ["Upload", "Copy link"])
}

@Test func `what the app is for beats what every app has, and the current buttons stay on offer`() {
    let found = [FoundShortcut("New Sketch", key("⌘N"), pages: 5), FoundShortcut("Comment", key("⌘/"), pages: 5), FoundShortcut("Upload", key("⌘U"), pages: 4)]
    let result = options(found, picks: [("Upload", "Sends the code")])
    #expect(result.buttons.map(\.command.title) == ["Upload", "Comment", "New Sketch"] + Pad.everyday.buttons.map(\.title))
    #expect(result.buttons.prefix(2).map(\.why) == ["Sends the code", "Listed on 5 of 5 websites"])
}

@Test func `slides from the app come before the ones that work everywhere`() {
    let found = [("Previous Tab", "⌃⇧Tab"), ("Next Tab", "⌃Tab"), ("Decrease Font Size", "⌘-"), ("Increase Font Size", "⌘="), ("Left sidebar", "⌘1"), ("Right sidebar", "⌘2")]
    let result = options(found.map { FoundShortcut($0.0, key($0.1), pages: 1) })
    #expect(Set(result.slides.map(\.control.title)) == ["Tabs", "Font Size", "Undo and redo", "Move through video", "Switch apps"])
    #expect(result.bottom.title == "Tabs" && result.right.title == "Font Size" && result.left == .undo)
}

@Test func `tools for programmers are only offered in their own apps`() {
    let found = [FoundShortcut("JavaScript Console", key("⌥⌘J"), pages: 5), FoundShortcut("Downloads", key("⇧⌘J"), pages: 1)]
    #expect(options(found).buttons.first?.command.title == "Downloads")
    #expect(!options(found).buttons.contains { $0.command.title == "JavaScript Console" })
    let forDevelopers = ControlOptions(found, pages: 5, pad: .everyday, isForDevelopers: true, symbol: { _ in "command" })
    #expect(forDevelopers.buttons.first?.command.title == "JavaScript Console")
}

@Test func `the best slides follow the app and what the AI picks`() {
    let found = [("Previous Song", "⌘←"), ("Next Song", "⌘→"), ("Go Back", "⌘["), ("Go Forward", "⌘]")].map { FoundShortcut($0.0, key($0.1), pages: 3) }
    #expect(options(found).bottom.title == "Song")
    let picked = ControlOptions(found, slidePicks: ["Back and forward"], pages: 5, pad: .everyday, symbol: { _ in "command" })
    #expect(picked.bottom.title == "Back and forward")
}

@Test func `a browser keeps moving through video, and the same keys can mean something else`() {
    let tabs = [("Show Previous Tab", "⇧⌘["), ("Show Next Tab", "⇧⌘]")].map { FoundShortcut($0.0, key($0.1), pages: 3) }
    let browser = options(tabs, pad: .browser)
    #expect(browser.bottom == .video)
    #expect(!browser.slides.contains { $0.control == .chats })
}

@Test func `window tabs that no website mentions are left out`() {
    let found = [("Show Previous Tab", "⌃⇧Tab"), ("Show Next Tab", "⌃Tab")].map { FoundShortcut($0.0, key($0.1), pages: 0, isInMenu: true) }
    #expect(!options(found).slides.contains { $0.control.title.contains("Tab") })
}

@Test func `odd buttons from an earlier search lose their place`() {
    var pad = Pad.browser
    pad.buttons = [Command("JavaScript Console", "command", .keys([key("⌥⌘J")])), Command("Select the last tab", "command", .keys([key("⌘9")]))]
    pad.bottom = .tabs
    let result = options([FoundShortcut("JavaScript Console", key("⌥⌘J"), pages: 5)], pad: pad)
    #expect(result.buttons.prefix(4).map(\.command) == Pad.browser.buttons)
    #expect(result.bottom == .video)
}
