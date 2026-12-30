import Testing
@testable import RimCore

@Test func `a shortcut spelled out in a sentence is used as it is`() {
    #expect(KeyStroke(spelledIn: "press command shift K")?.label == "⇧⌘K")
    #expect(KeyStroke(spelledIn: "⌘K please")?.label == "⌘K")
    #expect(KeyStroke(spelledIn: "ctrl + alt + T")?.label == "⌃⌥T")
}

@Test func `ordinary sentences spell no shortcut`() {
    for text in ["open a file", "save", "select all and copy", "go to the next tab", "control the volume", "make a shift table", "command", ""] {
        #expect(KeyStroke(spelledIn: text) == nil, "\(text)")
    }
}

@Test func `several shortcuts become one, but only shortcuts`() {
    let copy = Command("Copy", "doc.on.doc", .keys([KeyStroke(label: "⌘C")!])), all = Command.system.first { $0.title == "Select all" }!
    #expect(Command.sequence([all, copy])?.action.shortcut == "⌘A  ⌘C")
    #expect(Command.sequence([all, copy])?.title == "Select all + Copy")
    #expect(Command.sequence([all, .leftHalf]) == nil)
    #expect(Command.sequence([copy]) == nil)
}

@Test func `every system shortcut is different`() {
    #expect(Set(Command.system.map(\.action)).count == Command.system.count)
}

@Test func `words to type are taken exactly as written`() {
    #expect(Command.wordsToType(in: "write Thanks, talk soon!") == "Thanks, talk soon!")
    #expect(Command.wordsToType(in: "תכתוב תודה רבה") == "תודה רבה")
    #expect(Command.wordsToType(in: "Type: “hi there”") == "hi there")
    for text in ["type", "copy the text", "underwrite this", ""] { #expect(Command.wordsToType(in: text) == nil) }
}
