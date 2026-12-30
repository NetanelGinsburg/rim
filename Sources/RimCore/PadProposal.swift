import Foundation

/// Controls Claude suggests for an app, before `ControlOptions` has checked them.
public struct PadProposal: Codable, Equatable, Sendable {
    public struct Item: Codable, Equatable, Sendable {
        public var name: String
        /// The way Mac menus write it, such as ⇧⌘T.
        public var keys: String
        public var why: String

        public init(name: String, keys: String, why: String) {
            self.name = name
            self.keys = keys
            self.why = why
        }
    }

    public struct Slide: Codable, Equatable, Sendable {
        public var name: String
        public var back: Item
        public var forward: Item

        public init(name: String, back: Item, forward: Item) {
            self.name = name
            self.back = back
            self.forward = forward
        }
    }

    public var buttons: [Item]
    public var slides: [Slide]

    public init(buttons: [Item], slides: [Slide] = []) {
        self.buttons = buttons
        self.slides = slides
    }

    /// Never set up without the user asking for it by name: a slip of the finger would cost them something.
    static func isRisky(_ title: String, _ stroke: KeyStroke) -> Bool {
        let words = title.lowercased()
        let risky = ["quit", "delete", "erase", "log out", "shut down", "restart", "empty trash", "close all", "force", "discard", "clear"]
        if risky.contains(where: words.contains) { return true }
        // ⌘Q quits, ⇧⌘Q logs out, ⌃⌘Q locks, ⌥⌘Esc force-quits, and ⌘⌫ deletes, whatever an answer calls them.
        guard stroke.modifiers.contains(.command) else { return false }
        return ["Q", "⌫", "⌦"].contains(stroke.key.label) || (stroke.key == .escape && stroke.modifiers.contains(.option))
    }
}

extension PadProposal {
    /// The keyboard's top row already does these.
    private static let topRow = ["volume", "brightness", "mute", "play", "pause"]

    /// Pairs of opposite commands, such as Previous Tab and Next Tab.
    public static func slides(in menu: [Command]) -> [Slide] {
        let opposites = [("undo", "redo"), ("zoom out", "zoom in"), ("smaller", "bigger"), ("decrease", "increase"),
                         ("previous", "next"), ("backward", "forward"), ("back", "forward"), ("lower", "raise"),
                         ("down", "up"), ("left", "right"), ("outdent", "indent"), ("slower", "faster"), ("fold", "unfold"),
                         ("collapse", "expand"), ("behind", "front"), ("shorter", "longer")]
        // "Left sidebar" and "right sidebar" are no steps; "Move left" and "Move right" are.
        let steps = ["move", "nudge", "rotate", "turn", "seek", "skip", "jump", "go", "step", "trim", "tab", "pane", "layer", "space"]
        let byTitle = Dictionary(menu.map { ($0.title.lowercased(), $0) }) { first, _ in first }
        var slides: [Slide] = []
        for (back, forward) in opposites {
            for command in menu {
                let words = " \(command.title.lowercased()) "
                guard words.contains(" \(back) ") else { continue }
                if back == "left" || back == "down", !steps.contains(where: words.contains) { continue }
                let other = words.replacingOccurrences(of: " \(back) ", with: " \(forward) ").trimmingCharacters(in: .whitespaces)
                guard let partner = byTitle[other], let first = command.action.shortcut, let second = partner.action.shortcut,
                      !slides.contains(where: { $0.back.keys == first }) else { continue }
                slides.append(Slide(
                    name: slideName(command.title, partner.title, without: [back, forward]),
                    back: Item(name: command.title, keys: first, why: ""),
                    forward: Item(name: partner.title, keys: second, why: "")))
            }
        }
        return slides.filter { slide in !topRow.contains(where: slide.name.lowercased().contains) }
    }

    /// What both commands are about: "Tab" for Previous Tab and Next Tab.
    private static func slideName(_ back: String, _ forward: String, without words: [String]) -> String {
        if words[0] == "undo" { return "Undo and redo" }
        if words[0] == "zoom out" { return back.count > 12 ? back.replacing(/(?i)zoom out/, with: "Zoom") : "Zoom" }
        let kept = back.split(separator: " ").filter { !words.contains($0.lowercased()) }.joined(separator: " ")
        guard kept.count(where: \.isLetter) > 2, !["to", "in", "at", "the", "open", "select"].contains(kept.split(separator: " ").last?.lowercased()), !words.contains(where: { $0.contains(" ") }) else { return "\(back) / \(forward)" }
        return kept.prefix(1).uppercased() + kept.dropFirst()
    }

    /// The pair that moves between the main things in an app, such as its tabs or chats.
    public static func moving(among slides: [Slide]) -> Slide? {
        let places = ["tab", "chat", "session", "conversation", "message", "channel", "document", "note", "page", "slide",
                      "track", "song", "layer", "frame", "event", "day", "week", "month"]
        func isMove(_ slide: Slide) -> Bool { ["previous", "back"].contains(where: slide.back.name.lowercased().contains) }
        func words(_ slide: Slide) -> [String] { slide.back.name.lowercased().split(separator: " ").map(String.init) }
        let moves = slides.filter { isMove($0) && !words($0).contains("find") }
        for place in places {
            // The shortest name is the plain command: "Next Tab", not "Next Tab in Other Pane".
            let found = moves.filter { words($0).contains(place) }.min { $0.name.count < $1.name.count }
            if let found { return found }
        }
        return moves.first { ["Previous", "Back", "Go Back"].contains($0.back.name) } ?? moves.first
    }
}

extension KeyStroke {
    /// Reads "⇧⌘T", and also the way people and websites write it: "Cmd+Shift+T".
    public init?(label: String) {
        var rest = label.trimmingCharacters(in: .whitespacesAndNewlines)
        var modifiers: Modifiers = []
        let names: [(String, Modifiers)] = [
            ("⌘", .command), ("⇧", .shift), ("⌥", .option), ("⌃", .control),
            ("command", .command), ("cmd", .command), ("shift", .shift), ("option", .option), ("opt", .option),
            ("alt", .option), ("control", .control), ("ctrl", .control),
        ]
        while let (name, modifier) = names.first(where: { rest.lowercased().hasPrefix($0.0) }), rest.count > name.count {
            modifiers.insert(modifier)
            rest = String(rest.dropFirst(name.count)).trimmingCharacters(in: .whitespaces)
            // "⌘-" and "⌘+" are zoom, so a separator only counts when a key follows it.
            if rest.count > 1, let first = rest.first, "+- ".contains(first) { rest.removeFirst() }
            rest = rest.trimmingCharacters(in: .whitespaces)
        }
        let spellings = [
            "ENTER": "↩", "RETURN": "↩", "⏎": "↩", "⌅": "↩", "ESCAPE": "ESC", "⎋": "ESC", "⇥": "TAB", "␣": "SPACE", "SPACEBAR": "SPACE",
            "BACKSPACE": "⌫", "DELETE": "⌫", "UP": "↑", "DOWN": "↓", "LEFT": "←", "RIGHT": "→", "+": "=", "PLUS": "=", "MINUS": "-", "−": "-",
        ]
        let key = rest.uppercased()
        let shifted = ["?": "/", "{": "[", "}": "]", "<": ",", ">": ".", ":": ";", "~": "`", "|": "\\"]
        if let plain = shifted[key], let found = Key(label: plain) {
            self.init(found, modifiers.union(.shift))
        } else if let found = Key(label: spellings[key] ?? key) {
            self.init(found, modifiers)
        } else {
            return nil
        }
    }
}
