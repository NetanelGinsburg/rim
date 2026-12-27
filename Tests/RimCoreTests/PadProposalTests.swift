import Testing
@testable import RimCore

private func item(_ name: String, _ keys: String) -> PadProposal.Item { .init(name: name, keys: keys, why: "Because") }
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

@Test func `risky and made-up suggestions never reach the pad`() {
    let proposal = PadProposal(
        buttons: [item("Finish", "⌘Q"), item("Delete all", "⇧⌘D"), item("Tidy up", "⇧⌘D"), item("Slice", "⌘R"), item("Slice again", "⌘R"), item("Zap", "Left click")],
        left: .init(name: "Views", back: item("Top", "⌘1"), forward: item("Wipe", "⌘⌫")))
    let result = proposal.apply(to: .everyday, menu: menu([("Delete all", "⇧⌘D")])) { _ in "star" }
    #expect(result.pad.buttons.map(\.title) == ["Slice"])
    #expect(result.pad.left == Pad.everyday.left)
    #expect(result.notes.map(\.isInMenu) == [false])
}

@Test func `an answer with nothing usable changes nothing`() {
    let result = PadProposal(buttons: [item("", "⌘R"), item("Hmm", "nope")]).apply(to: .claude, menu: []) { _ in "star" }
    #expect(result.pad == .claude)
    #expect(result.notes.isEmpty)
}

@Test func `at most four buttons are set, and the app's menus confirm them`() {
    let proposal = PadProposal(buttons: ["A", "B", "C", "D", "E"].map { item("Do \($0)", "⌘\($0)") })
    let result = proposal.apply(to: .everyday, menu: menu([("Do A", "⌘A")])) { _ in "star" }
    #expect(result.pad.buttons.count == 4)
    #expect(result.notes.map(\.isInMenu) == [true, false, false, false])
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
    #expect(!PadProposal.buttonCandidates(in: commands).contains { $0.title.contains("Volume") })
}
