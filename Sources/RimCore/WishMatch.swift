import Foundation

/// Matching that needs no AI, so it is instant and works while the user types.
public enum WishMatch {
    private static let openVerbs: Set<String> = [
        "open", "opens", "opening", "launch", "launches", "start", "starts", "run", "runs", "show", "shows", "switch", "go", "bring",
        "פתח", "פתחי", "תפתח", "תפתחי", "לפתוח", "פותח", "פותחת", "תפעיל", "הפעל", "להפעיל", "תעבור", "עבור", "לעבור",
    ]
    private static let fillers: Set<String> = [
        "the", "a", "an", "my", "up", "to", "app", "application", "program", "please", "for", "me", "it", "that", "will", "can", "you",
        "את", "אל", "לי", "בבקשה", "אפליקציה", "אפליקציית", "האפליקציה", "תוכנה", "תוכנת", "התוכנה",
    ]

    /// The apps meant by "open Claude", "make a shape that opens Claude" or just "claude", the best match first.
    /// Empty when the sentence asks for something else, such as "open a new chat in Claude".
    public static func apps(in wish: String, among apps: [Command]) -> [Command] {
        var words = words(wish)
        let verb = words.lastIndex(where: openVerbs.contains)
        if let verb { words = Array(words[(verb + 1)...]) }
        words.removeAll(where: fillers.contains)
        let wanted = words.joined()
        guard wanted.count > 1 else { return [] }
        let sound = verb != nil && words.contains(where: isHebrew) ? consonants(wanted) : ""

        func rank(_ app: Command) -> Int? {
            let parts = Self.words(app.title)
            let name = parts.joined()
            if name == wanted { return 0 }
            // Without "open", part of a name could mean anything.
            guard verb != nil else { return nil }
            if parts.indices.contains(where: { parts[$0...].prefix(words.count) == words[...] }) { return 1 }
            if wanted.count > 2, name.hasPrefix(wanted) { return 2 }
            if sound.count > 2, consonants(name) == sound { return 1 }
            if sound.count > 2, parts.contains(where: { consonants($0) == sound }) { return 2 }
            return nil
        }
        // Sorting keeps the order of equals.
        return apps.compactMap { app in rank(app).map { (app, $0) } }.sorted { $0.1 < $1.1 }.prefix(3).map(\.0)
    }

    /// Whether every word that matters starts a word of the title: "screen lock" finds "Lock screen".
    public static func fits(_ search: String, _ title: String) -> Bool {
        if title.localizedCaseInsensitiveContains(search.trimmingCharacters(in: .whitespaces)) { return true }
        let wanted = words(search).filter { !fillers.contains($0) && !openVerbs.contains($0) }
        let parts = words(title)
        return !wanted.isEmpty && wanted.allSatisfy { word in parts.contains { $0.hasPrefix(word) } }
    }

    private static func words(_ text: String) -> [String] {
        text.lowercased().split { !$0.isLetter && !$0.isNumber }.map(String.init)
    }

    private static func isHebrew(_ word: String) -> Bool { word.unicodeScalars.contains { (0x5D0...0x5EA).contains($0.value) } }

    /// What is left of a name when Hebrew and English spell it the same way: Claude and קלוד are both "kld".
    static func consonants(_ name: String) -> String {
        let sounds: [Character: String] = [
            "ב": "b", "ג": "g", "ד": "d", "ז": "z", "ט": "t", "כ": "k", "ך": "k", "ל": "l", "מ": "m", "ם": "m", "נ": "n", "ן": "n",
            "ס": "s", "פ": "p", "ף": "p", "צ": "ts", "ץ": "ts", "ק": "k", "ר": "r", "ש": "s", "ת": "t",
            "b": "b", "c": "k", "d": "d", "f": "p", "g": "g", "j": "g", "k": "k", "l": "l", "m": "m", "n": "n", "p": "p", "q": "k",
            "r": "r", "s": "s", "t": "t", "v": "b", "x": "ks", "z": "z",
        ]
        return name.lowercased().compactMap { sounds[$0] }.joined().reduce(into: "") { if $0.last != $1 { $0.append($1) } }
    }
}
