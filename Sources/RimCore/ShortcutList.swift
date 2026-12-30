import Foundation

/// A shortcut and what it does, as web pages or an app's menus list it.
public struct FoundShortcut: Equatable, Sendable {
    public var name: String
    public var stroke: KeyStroke
    /// How many pages list it. Shortcuts that people use a lot are on nearly every page.
    public var pages: Int
    public var isInMenu: Bool

    public init(_ name: String, _ stroke: KeyStroke, pages: Int = 0, isInMenu: Bool = false) {
        self.name = name
        self.stroke = stroke
        self.pages = pages
        self.isInMenu = isInMenu
    }
}

/// Reads the shortcuts out of web pages. Plain rules, no AI, so nothing can be made up.
public enum ShortcutList {
    /// Every shortcut on the pages, the most listed first.
    public static func read(_ pages: [WebNotes.Page]) -> [FoundShortcut] {
        var names: [KeyStroke: [String]] = [:], order: [KeyStroke] = []
        for page in pages {
            var seen: Set<KeyStroke> = []
            for (name, stroke) in pairs(in: page.markdown) where seen.insert(stroke).inserted {
                if names[stroke] == nil { order.append(stroke) }
                names[stroke, default: []].append(name)
            }
        }
        // Pages for Windows say Ctrl where the Mac has ⌘.
        let commands = Set(order.filter { $0.modifiers.contains(.command) })
        let macNames = Set(commands.flatMap { names[$0]! }.map(plain))
        return order.compactMap { stroke -> FoundShortcut? in
            let all = names[stroke]!
            if stroke.modifiers.contains(.control), !stroke.modifiers.contains(.command) {
                let mac = KeyStroke(stroke.key, stroke.modifiers.subtracting(.control).union(.command))
                if commands.contains(mac) || all.contains(where: { macNames.contains(plain($0)) }) { return nil }
            }
            return FoundShortcut(bestName(all), stroke, pages: all.count)
        }
        .sorted { $0.pages > $1.pages }
    }

    /// Adds the app's own menus, which are always right, to what the websites say.
    public static func merge(_ web: [FoundShortcut], menu: [Command]) -> [FoundShortcut] {
        var web = web
        let own = menu.compactMap { command -> FoundShortcut? in
            guard case .keys(let strokes) = command.action, strokes.count == 1 else { return nil }
            let same = web.filter { $0.stroke == strokes[0] || plain($0.name) == plain(command.title) }
            web.removeAll(where: same.contains)
            return FoundShortcut(command.title, strokes[0], pages: same.map(\.pages).max() ?? 0, isInMenu: true)
        }
        return (own + web).sorted { $0.pages > $1.pages }
    }

    static func plain(_ title: String) -> String { title.lowercased().filter { $0.isLetter || $0.isNumber } }

    /// The name most pages use; of equals, the shortest one that still says something.
    private static func bestName(_ names: [String]) -> String {
        let counts = Dictionary(names.map { (plain($0), 1) }, uniquingKeysWith: +)
        return names.min { (-counts[plain($0)]!, $0.count) < (-counts[plain($1)]!, $1.count) }!
    }

    private enum Piece { case name(String), stroke(KeyStroke) }

    static func pairs(in markdown: String) -> [(String, KeyStroke)] {
        var found: [(String, KeyStroke)] = [], run: [Piece] = []

        // Some pages put the name and the shortcut on lines of their own, in either order.
        func finishRun() {
            defer { run = [] }
            guard case .stroke = run.last else {
                for (first, second) in zip(run, run.dropFirst()) {
                    if case .stroke(let stroke) = first, case .name(let name) = second { found.append((name, stroke)) }
                }
                return
            }
            for (first, second) in zip(run, run.dropFirst()) {
                if case .name(let name) = first, case .stroke(let stroke) = second { found.append((name, stroke)) }
            }
        }

        let text = WebNotes.macColumns(markdown)
            .replacing(/!?\[([^\]]*)\]\([^)]*\)/) { $0.1 }
            .replacing(/<[^>]+>|https?:\/\/\S+/, with: " ")
            .replacing(/[`*]|\\(?=[|`\[\]])/, with: "")
        for line in text.split(separator: "\n").map({ $0.trimmingCharacters(in: .whitespaces) }) where !line.isEmpty {
            if line.contains("|") {
                finishRun()
                let cells = line.split(separator: "|").map { $0.trimmingCharacters(in: .whitespaces) }.filter { !$0.isEmpty }
                if cells.count > 1, let two = twoInOne(cells) { found += two; continue }
                guard cells.count > 1, let key = cells.firstIndex(where: { stroke($0) != nil }), let stroke = stroke(cells[key]),
                      let name = cells.enumerated().first(where: { $0.offset != key && self.stroke($0.element) == nil && name($0.element) != nil })
                else { continue }
                found.append((self.name(name.element)!, stroke))
                continue
            }
            if line.hasPrefix("#") || line.hasPrefix("---") { finishRun(); continue }
            let line = line.replacing(/^([-•–]|\d+[.)])\s+/, with: "")
            if let pair = split(line) {
                finishRun()
                found.append(pair)
            } else if let stroke = stroke(line), !stroke.modifiers.isEmpty || line.first == "F" {
                run.append(.stroke(stroke))
            } else if line.count <= 60, let name = name(line) {
                run.append(.name(name))
            } else {
                finishRun()
            }
        }
        finishRun()
        return found
    }

    /// "Upload: Cmd+U", "Cmd+U – Upload", "Upload (Cmd+U)" and "Upload Cmd+U".
    private static func split(_ line: String) -> (String, KeyStroke)? {
        guard line.count <= 110 else { return nil }
        for separator in [": ", " – ", " — ", " - ", " = ", " → "] {
            guard let range = line.range(of: separator) else { continue }
            let sides = [String(line[..<range.lowerBound]), String(line[range.upperBound...])]
            if let stroke = stroke(sides[0]), let name = name(sides[1]) { return (name, stroke) }
            if let stroke = stroke(sides[1]), let name = name(sides[0]) { return (name, stroke) }
        }
        if let match = line.firstMatch(of: /^(.+?)\s*\(([^)]+)\)$/), let stroke = stroke(String(match.2)), let name = name(String(match.1)) {
            return (name, stroke)
        }
        // Without a separator only something with ⌘, ⌥, ⌃ or ⇧ is clearly a shortcut.
        let words = line.split(separator: " ").map(String.init)
        guard words.count > 1 else { return nil }
        for size in stride(from: min(6, words.count - 1), through: 1, by: -1) {
            for (keys, rest) in [(words.suffix(size), words.dropLast(size)), (words.prefix(size), words.dropFirst(size))] {
                if let stroke = stroke(keys.joined(separator: " ")), !stroke.modifiers.isEmpty, let name = name(rest.joined(separator: " ")) {
                    return (name, stroke)
                }
            }
        }
        return nil
    }

    /// "Move line down / up" with "⌥↓ / ⌥↑" is two shortcuts.
    private static func twoInOne(_ cells: [String]) -> [(String, KeyStroke)]? {
        for cell in cells {
            guard let match = cell.firstMatch(of: /^(.*?)([A-Za-z]+) ?\/ ?([A-Za-z]+)(.*)$/) else { continue }
            for keys in cells where keys != cell {
                for separator in [" / ", "/", " or ", ", "] {
                    let strokes = keys.components(separatedBy: separator).compactMap(KeyStroke.init(label:))
                    guard strokes.count == 2, keys.components(separatedBy: separator).count == 2,
                          let first = name("\(match.1)\(match.2)\(match.4)"), let second = name("\(match.1)\(match.3)\(match.4)") else { continue }
                    return [(first, strokes[0]), (second, strokes[1])]
                }
            }
        }
        return nil
    }

    /// The first shortcut, if there is nothing else in the text.
    static func stroke(_ text: String) -> KeyStroke? {
        let text = text.trimmingCharacters(in: .whitespaces)
        guard !text.isEmpty, text.count < 40 else { return nil }
        if let stroke = KeyStroke(label: text) { return stroke }
        for separator in [" or ", " / ", ", ", " | "] where text.contains(separator) {
            let parts = text.components(separatedBy: separator).map(KeyStroke.init(label:))
            // "⌘K, ⌘S" is two steps on some pages and two choices on others, so only a clear "or" counts.
            if separator == ", " { return nil }
            if parts.allSatisfy({ $0 != nil }) { return parts[0] }
        }
        return nil
    }

    /// A short name for what a shortcut does, or nothing if the text is something else.
    static func name(_ text: String) -> String? {
        var text = text.replacing(/\s*\([^)]*\)/, with: "").trimmingCharacters(in: CharacterSet(charactersIn: " .:;,-–—\""))
        var words = text.split(separator: " ")
        if words.count > 5, text.count > 40 {
            // "Draw Wires Starts a new wire. …" is a title run together with its description.
            let title = words.prefix { $0.first?.isUppercase == true }
            guard title.count > 2, title.count < words.count else { return nil }
            words = Array(title.dropLast())
            text = words.joined(separator: " ")
        }
        let headings: Set<String> = ["action", "shortcut", "shortcuts", "mac", "macos", "windows", "linux", "key", "keys", "description", "function", "command", "general"]
        guard text.count <= 40, text.split(separator: " ").contains(where: { $0.count(where: \.isLetter) >= 3 && KeyStroke(label: "\($0)+A") == nil }),
              !text.contains(/(\b\w\b.*){4}/), !headings.contains(text.lowercased()), stroke(text) == nil else { return nil }
        return text.prefix(1).uppercased() + text.dropFirst()
    }
}
