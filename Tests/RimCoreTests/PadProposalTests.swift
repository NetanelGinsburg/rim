import Testing
@testable import RimCore

private func menu(_ commands: [(String, String)]) -> [Command] {
    commands.map { Command($0.0, "command", .keys([KeyStroke(label: $0.1)!])) }
}

@Test(arguments: [
    ("⇧⌘T", "⇧⌘T"), ("Cmd+Shift+T", "⇧⌘T"), ("⌘-", "⌘-"), ("Cmd + -", "⌘-"), ("⌘+", "⌘="), ("Command-Option-Right", "⌥⌘→"),
    ("Ctrl+Tab", "⌃Tab"), ("Esc", "Esc"), ("Shift+R", "⇧R"), ("a", "A"), ("⌘Enter", "⌘↩"), ("?", "⇧/"), ("F5", "F5"), ("⌃⌘]", "⌃⌘]"),
])
func `shortcuts are read however they are written`(text: String, label: String) {
    #expect(KeyStroke(label: text)?.label == label)
}

@Test(arguments: ["", "⌘", "Click", "G then X", "⌘K ⌘S", "Fn+E"])
func `text that is not one shortcut is refused`(text: String) {
    #expect(KeyStroke(label: text) == nil)
}

@Test func `opposite menu commands become slides`() {
    let slides = PadProposal.slides(in: menu([
        ("Undo", "⌘Z"), ("Redo", "⇧⌘Z"), ("Select Next Tab", "⌃Tab"), ("Select Previous Tab", "⌃⇧Tab"), ("Back", "⌘["), ("Forward", "⌘]"), ("Playback", "⌘P"),
    ]))
    #expect(slides.map(\.back.name) == ["Undo", "Select Previous Tab", "Back"])
    #expect(slides.map(\.forward.keys) == ["⇧⌘Z", "⌃Tab", "⌘]"])
}

@Test func `the bottom edge moves between tabs or chats before anything else`() {
    let commands = menu([
        ("Find Previous", "⇧⌘G"), ("Find Next", "⌘G"), ("Previous Tab in Pane", "⌃1"), ("Next Tab in Pane", "⌃2"),
        ("Previous Tab", "⌃⇧Tab"), ("Next Tab", "⌃Tab"), ("Back", "⌘["), ("Forward", "⌘]"), ("Volume Down", "⌘↓"), ("Volume Up", "⌘↑"),
    ])
    let slides = PadProposal.slides(in: commands)
    #expect(!slides.contains { $0.name.contains("Volume") })
    #expect(PadProposal.moving(among: slides)?.back.name == "Previous Tab")
    #expect(PadProposal.moving(among: slides.filter { !$0.name.contains("Tab") })?.back.name == "Back")
    #expect(PadProposal.moving(among: slides.filter { $0.name.contains("Find") }) == nil)
}
