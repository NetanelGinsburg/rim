import Testing
@testable import RimCore

private let table = """
    Some long introduction to the app for people and teams.
    | Grab | `G` |
    | Rotate | R |
    | Loop cut | Ctrl + R |
    | Bevel | ctrl-b |
    | Comment | ⌘/ |
    | Edit mode | Tab |
    | [Palette](https://example.com/x) | Shift+Cmd+P |
    The end of it, with thanks to you.
    """
private let notes = WebNotes([.init(title: "Shortcuts", markdown: table)])

@Test(arguments: ["G", "Ctrl+R", "⌃R", "Ctrl B", "Cmd+/", "Tab", "⇧⌘P"])
func `shortcuts on the page are recognised`(keys: String) { #expect(notes.mentions(keys)) }

@Test(arguments: ["S", "Ctrl+K", "⌘R", "", "F5"])
func `made-up shortcuts are not`(keys: String) { #expect(!notes.mentions(keys)) }

@Test func `pages without shortcuts or in another language are skipped`() {
    #expect(WebNotes([.init(title: "News", markdown: "The app is great and you will love it for work.")]).isEmpty)
    #expect(WebNotes([.init(title: "Atajos", markdown: String(repeating: "Mover componente Ctrl + M\n", count: 20))]).isEmpty)
    #expect(WebNotes([]).isEmpty)
}

@Test func `long pages are cut to their shortcuts`() {
    let filler = String(repeating: "This is the story of an app and of the people who make it for you.\n", count: 300)
    let notes = WebNotes([.init(title: "Long", markdown: filler + table + filler)], limit: 1500)
    #expect(notes.text.count <= 1500)
    #expect(notes.mentions("Ctrl+R"))
}

@Test func `picks from the web are checked and the menus win`() {
    func item(_ name: String, _ keys: String) -> PadProposal.Item { .init(name: name, keys: keys, why: "") }
    let menu = [Command("Loop Cut", "", .keys([KeyStroke(label: "⌘R")!])), Command("Undo", "", .keys([KeyStroke(label: "⌘Z")!])),
                Command("Redo", "", .keys([KeyStroke(label: "⇧⌘Z")!]))]
    let result = PadProposal.fromWeb(
        [item("Grab", "G"), item("Loop cut", "Ctrl+R"), item("Made up", "⌘K"), item("Pan left", "R"), item("Delete", "G")], notes: notes, menu: menu)
    #expect(result.buttons.map(\.name) == ["Grab", "Loop cut"])
    #expect(result.buttons.map(\.keys) == ["G", "⌘R"])
    #expect(result.left?.forward.keys == "⇧⌘Z")
}

@Test func `a list of results is split into pages`() {
    let pages = WebNotes.pages(fromList: "Title: One\nURL: x\nGrab G\n\n---\n\nTitle: Two\nSubtitle: no\n")
    #expect(pages.map(\.title) == ["One", "Two"])
    #expect(pages.first?.markdown.contains("Grab G") == true)
    #expect(WebNotes.pages(fromList: "Nothing found").isEmpty)
}

@Test func `only the Mac column of a table is kept`() {
    let rows = ["Wire | W | W", "Zoom out | Ctrl+1 | Cmd+1", "Route | X | X", "Flip | F | F", "Find it for you | Ctrl+9 | Cmd+9", "Go to the end of it | End | End"]
    let page = "The shortcuts for you and the team.\n| Action | Windows / Linux | Mac |\n| --- | --- | --- |\n" + rows.map { "| \($0) |" }.joined(separator: "\n")
    let notes = WebNotes([.init(title: "Both", markdown: page)])
    #expect(notes.text.contains("Wire W\n"))
    #expect(notes.mentions("⌘1") && !notes.mentions("⌃1"))
}

@Test(arguments: [("Grab", "G", true), ("Rotate", "G", false), ("Loop cut", "Ctrl+R", true), ("Bevel", "Ctrl+R", false), ("Comments", "⌘/", true),
                  ("Route track", "X", true), ("Place via", "X", false), ("Place via", "V", true), ("Duplicate", "⇧D", true)])
func `a shortcut has to belong to its action`(name: String, keys: String, isRight: Bool) {
    let notes = WebNotes([.init(title: "Shortcuts", markdown: table + "\nThe ones for you are X (route track), V (place via while routing) and more.\nDuplicate\nShift + D\n")])
    #expect(notes.mentions(keys, for: name) == isRight)
}

@Test(arguments: [("Zen mode", "⌘K", false), ("Preview", "⌘K", false), ("Sidebar", "⌘B", true), ("Terminal", "⌃J", true)])
func `half of a two-step shortcut is refused`(name: String, keys: String, isRight: Bool) {
    let notes = WebNotes([.init(title: "Shortcuts", markdown: table + "\n| Zen mode | ⌘K Z |\n| Preview | ⌘K ⌘S |\n| Sidebar | ⌘B |\n| Terminal | ⌃J |")])
    #expect(notes.mentions(keys, for: name) == isRight)
}
