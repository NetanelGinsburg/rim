import Foundation

/// Controls an AI suggests for an app, before Rim has checked them.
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
    public var left: Slide?
    public var right: Slide?
    public var bottom: Slide?

    public init(buttons: [Item], left: Slide? = nil, right: Slide? = nil, bottom: Slide? = nil) {
        self.buttons = buttons
        self.left = left
        self.right = right
        self.bottom = bottom
    }

    /// The pad with the controls that passed. A slot where nothing passed keeps what it had.
    /// - Parameter menu: the app's own commands; empty if they couldn't be read.
    /// - Parameter symbol: a picture for a command name.
    public func apply(to pad: Pad, menu: [Command], symbol: (String) -> String) -> (pad: Pad, notes: [Note]) {
        var pad = pad
        var notes: [Note] = []

        func check(_ item: Item) -> (Command, Note)? {
            guard let stroke = KeyStroke(label: item.keys), !Self.isRisky(item.name, stroke) else { return nil }
            let match = menu.first { $0.action == .keys([stroke]) }
            if let match, Self.isRisky(match.title, stroke) { return nil }
            let title = String(item.name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(24))
            guard !title.isEmpty else { return nil }
            let command = Command(title, symbol(match.map { "\(title) \($0.title)" } ?? title), .keys([stroke]))
            return (command, Note(command: command, why: item.why, isInMenu: match != nil))
        }

        var seen: Set<Action> = []
        let checked = buttons.compactMap(check).filter { seen.insert($0.0.action).inserted }.prefix(Pad.maxButtons)
        if !checked.isEmpty {
            pad.buttons = checked.map(\.0)
            notes += checked.map(\.1)
        }
        for (path, slide) in [(\Pad.left, left), (\Pad.right, right), (\Pad.bottom, bottom)] {
            guard let slide, let back = check(slide.back), let forward = check(slide.forward),
                  back.0.action != forward.0.action else { continue }
            pad[keyPath: path] = .steps(StepControl(slide.name, back: back.0, forward: forward.0, spacing: 7))
            notes += [back.1, forward.1]
        }
        return (pad, notes)
    }

    /// Why a control was chosen, and whether the app's menus confirm its shortcut.
    public struct Note: Hashable, Sendable {
        public let command: Command
        public let why: String
        public let isInMenu: Bool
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

    /// Commands worth offering as a button: no quitting, deleting, or housekeeping.
    public static func buttonCandidates(in menu: [Command]) -> [Command] {
        let dull = ["hide ", "minimize", "settings", "preferences", "help", "about", "undo", "redo", "cut", "copy", "paste",
                    "select all", "zoom in", "zoom out", "actual size", "print", "close window", "report", "spelling",
                    "check document", "full screen", "new window", "use selection", "jump to selection", "always"] + topRow
        return menu.filter { command in
            guard case .keys(let strokes) = command.action, let stroke = strokes.first else { return false }
            let title = command.title.lowercased()
            return title != "close" && !isRisky(title, stroke) && !dull.contains(where: title.hasPrefix)
        }
    }

    /// Pairs of opposite commands, such as Previous Tab and Next Tab.
    public static func slides(in menu: [Command]) -> [Slide] {
        let opposites = [("undo", "redo"), ("zoom out", "zoom in"), ("smaller", "bigger"), ("decrease", "increase"),
                         ("previous", "next"), ("backward", "forward"), ("back", "forward"), ("lower", "raise"),
                         ("down", "up"), ("left", "right")]
        let byTitle = Dictionary(menu.map { ($0.title.lowercased(), $0) }) { first, _ in first }
        var slides: [Slide] = []
        for (back, forward) in opposites {
            for command in menu {
                let words = " \(command.title.lowercased()) "
                guard words.contains(" \(back) ") else { continue }
                let other = words.replacingOccurrences(of: " \(back) ", with: " \(forward) ").trimmingCharacters(in: .whitespaces)
                guard let partner = byTitle[other], let first = command.action.shortcut, let second = partner.action.shortcut,
                      !slides.contains(where: { $0.back.keys == first }) else { continue }
                slides.append(Slide(
                    name: "\(command.title) / \(partner.title)",
                    back: Item(name: command.title, keys: first, why: ""),
                    forward: Item(name: partner.title, keys: second, why: "")))
            }
        }
        return slides.filter { slide in !topRow.contains(where: slide.name.lowercased().contains) }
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
