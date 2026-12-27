import Foundation

/// The parts of web pages that list shortcuts, short enough for a small model to read.
public struct WebNotes: Sendable {
    public struct Page: Sendable {
        public var title: String
        public var markdown: String

        public init(title: String, markdown: String) {
            self.title = title
            self.markdown = markdown
        }
    }

    public let text: String
    private let entries: [Entry]

    /// One line, or one part of a sentence that lists several shortcuts.
    private struct Entry { var text: String; var squeezed: String; var words: [String] }

    /// - Parameter limit: the most characters to keep, shared by the first pages that list shortcuts.
    public init(_ pages: [Page], limit: Int = 9000) {
        let useful = pages.map { ($0.title, Self.lines(of: $0.markdown)) }.filter { Self.isUseful($0.1) }.prefix(4)
        var parts: [String] = [], room = limit
        for (index, (title, lines)) in useful.enumerated() {
            // What a short page leaves over goes to the next ones.
            let share = room / (useful.count - index)
            parts.append("PAGE: \(title.prefix(100))\n" + Self.densest(lines, limit: share - 110).joined(separator: "\n"))
            room -= parts[index].count + 2
        }
        text = parts.joined(separator: "\n\n")
        var entries: [Entry] = [], heading = ""
        for line in text.split(separator: "\n") where !line.hasPrefix("PAGE: ") {
            for part in line.components(separatedBy: ", ") {
                let words = Self.words(of: part)
                // Some pages put the action on one line and its shortcut on the next.
                let text = words.isEmpty ? heading + " " + part : part
                entries.append(Entry(text: text, squeezed: Self.squeeze(text), words: words.isEmpty ? Self.words(of: heading) : words))
                heading = words.isEmpty ? "" : part
            }
        }
        self.entries = entries
    }

    public var isEmpty: Bool { text.isEmpty }

    /// Splits a list of results where each one starts with a "Title:" line.
    public static func pages(fromList text: String) -> [Page] {
        "\n\(text)".components(separatedBy: "\nTitle: ").dropFirst().map { part in
            let lines = part.split(separator: "\n", maxSplits: 1, omittingEmptySubsequences: false)
            return Page(title: String(lines[0]), markdown: lines.count > 1 ? String(lines[1]) : "")
        }
    }

    /// Whether a page really mentions the shortcut. Models sometimes make one up.
    /// - Parameter action: if given, the shortcut has to be listed with that action, not just anywhere.
    public func mentions(_ keys: String, for action: String? = nil) -> Bool {
        let wanted = action.map(Self.words) ?? []
        if action != nil, wanted.isEmpty { return false }
        return entries.contains { entry in
            // "Duplicate" also finds "Duplicating".
            wanted.allSatisfy { word in entry.words.contains { $0.hasPrefix(word.prefix(max(4, word.count - 2))) } } && Self.mentions(keys, in: entry)
        }
    }

    /// The words that say what a shortcut does.
    private static func words(of text: String) -> [String] {
        let ignored: Set<String> = ["command", "cmd", "shift", "option", "opt", "alt", "control", "ctrl", "tab", "space", "enter",
                                    "return", "esc", "key", "keys", "the", "and", "for", "with", "all", "page", "arrow"]
        return text.lowercased().split { !$0.isLetter }.map(String.init).filter { $0.count > 2 && !ignored.contains($0) }
    }

    private static func mentions(_ keys: String, in entry: Entry) -> Bool {
        let keys = keys.trimmingCharacters(in: .whitespaces)
        guard !keys.isEmpty else { return false }
        // A single letter is in every word, so it has to stand alone.
        if keys.count == 1, let letter = keys.first, letter.isLetter || letter.isNumber {
            return entry.text.split { !$0.isLetter && !$0.isNumber && $0 != "'" && $0 != "’" }.contains { $0 == keys.uppercased() }
        }
        let wanted = squeeze(keys)
        guard let found = entry.squeezed.range(of: wanted) else { return false }
        // "⌘K ⌘S" and "⌘K Enter" are two steps, so ⌘K alone would do nothing.
        let rest = entry.squeezed[found.upperBound...]
        let isTwoSteps = rest != wanted[...] && (rest.count == 1 || ["enter", "tab", "space"].contains(rest)
            || (rest.count < 8 && "⌘⌥⌃⇧".contains(rest.first ?? " ") && rest.first == wanted.first))
        return !isTwoSteps
    }

    /// The same shortcut is written "Ctrl + B", "ctrl-b" and "⌃B".
    private static func squeeze(_ text: String) -> String {
        var text = text.lowercased()
        for (sign, words) in [("⌘", ["command", "cmd"]), ("⌥", ["option", "opt", "alt"]), ("⌃", ["control", "ctrl"]), ("⇧", ["shift"])] {
            for word in words { text = text.replacingOccurrences(of: word, with: sign) }
        }
        return text.filter { !" +-\t".contains($0) }
    }

    private static func lines(of markdown: String) -> [String] {
        macColumns(markdown)
            .replacing(/!?\[([^\]]*)\]\([^)]*\)/) { $0.1 }
            .replacing(/<[^>]+>|https?:\/\/\S+|-{3,}|[`*|]/, with: " ")
            .split(separator: "\n")
            .map { $0.split(separator: " ").joined(separator: " ") }
            .filter { !$0.isEmpty && !$0.contains("$$") && !$0.contains("boxed{") }
            .map { String($0.prefix(240)) }
    }

    /// Many tables have a column for Windows and one for the Mac. Only the Mac's is kept.
    private static func macColumns(_ markdown: String) -> String {
        var dropped: Set<Int> = []
        return markdown.split(separator: "\n", omittingEmptySubsequences: false).map { line -> String in
            guard line.contains("|") else { dropped = []; return String(line) }
            let cells = line.split(separator: "|", omittingEmptySubsequences: false).map(String.init)
            func columns(_ names: Set<String>) -> Set<Int> {
                Set(cells.indices.filter { index in
                    cells[index].count < 30 && cells[index].lowercased().split { !$0.isLetter }.contains { names.contains(String($0)) }
                })
            }
            let mac = columns(["mac", "macos"]), others = columns(["windows", "win", "linux", "pc"])
            if !mac.isEmpty, !others.isEmpty { dropped = others.subtracting(mac) }
            return cells.enumerated().filter { !dropped.contains($0.offset) }.map(\.element).joined(separator: "|")
        }.joined(separator: "\n")
    }

    private static func listsShortcut(_ line: String) -> Bool {
        line.count < 200 && line.contains(
            /\b([Cc]trl|CTRL|[Cc]ontrol|[Cc]md|CMD|[Cc]ommand|[Ss]hift|SHIFT|[Aa]lt|ALT|[Oo]ption|Tab|TAB|Space|Esc|Enter|F\d{1,2})\b|[⌘⌥⇧⌃]|(^|\s)[B-HJ-Z](\s|$)/)
    }

    /// In English, and with more than a couple of shortcuts.
    private static func isUseful(_ lines: [String]) -> Bool {
        let words = lines.prefix(200).joined(separator: " ").lowercased().split(separator: " ")
        let english: Set<Substring> = ["the", "and", "to", "of", "for", "with", "you", "or", "in"]
        return words.count { english.contains($0) } >= 5 && lines.count(where: listsShortcut) >= 5
    }

    /// The stretch of the page with the most shortcuts, so introductions and footers fall away.
    private static func densest(_ lines: [String], limit: Int) -> ArraySlice<String> {
        let hits = lines.map { line in
            // "The most used shortcuts are…" is worth more than any table.
            (listsShortcut(line) ? 1 : 0) + (line.contains(/(?i)most[ -](used|common|important)|essential|every day/) ? 8 : 0)
        }
        var best = 0..<0, most = -1, end = 0, size = 0, count = 0
        for start in lines.indices {
            while end < lines.count, size + lines[end].count < limit {
                size += lines[end].count + 1
                count += hits[end]
                end += 1
            }
            if count > most { (best, most) = (start..<end, count) }
            guard end > start else { end = start + 1; continue }
            size -= lines[start].count + 1
            count -= hits[start]
        }
        return lines[best]
    }
}

extension PadProposal {
    /// What an AI chose from web pages, with everything it made up or that isn't worth a button removed.
    /// - Parameter menu: the app's own commands. Their shortcuts win, because many pages list the Windows ones.
    public static func fromWeb(_ picks: [Item], notes: WebNotes, menu: [Command]) -> PadProposal {
        let byTitle = Dictionary(menu.map { (plain($0.title), $0) }) { first, _ in first }
        let buttons = picks.compactMap { pick -> Item? in
            var pick = pick
            if let keys = byTitle[plain(pick.name)]?.action.shortcut {
                pick.keys = keys
            } else if !notes.mentions(pick.keys, for: pick.name) {
                return nil
            }
            // The same rules as for commands from a menu, plus moving the view, which fingers do better.
            guard let stroke = KeyStroke(label: pick.keys),
                  !["pan ", "scroll", "save", "open"].contains(where: pick.name.lowercased().hasPrefix),
                  !buttonCandidates(in: [Command(pick.name, "", .keys([stroke]))]).isEmpty else { return nil }
            return pick
        }
        return PadProposal(buttons: buttons).addingSlides(from: menu)
    }

    /// Pairs of opposites are easy to recognise in a menu, so no AI is needed for the edges.
    public func addingSlides(from menu: [Command]) -> PadProposal {
        let slides = Self.slides(in: menu)
        var result = self
        result.left = slides.first { $0.back.name == "Undo" }
        result.right = slides.first { ["zoom out", "smaller"].contains(where: $0.back.name.lowercased().contains) }
        result.bottom = Self.moving(among: slides)
        return result
    }

    private static func plain(_ title: String) -> String { title.lowercased().filter { $0.isLetter || $0.isNumber } }
}
