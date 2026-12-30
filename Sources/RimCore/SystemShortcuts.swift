import Foundation

extension Command {
    /// What macOS itself does in nearly every app. Offered when the user describes something, not in the list to browse.
    public static let system: [Command] = [
        make("Spotlight search", "magnifyingglass", "⌘Space"),
        make("Lock screen", "lock", "⌃⌘Q"),
        make("Show all windows", "macwindow.on.rectangle", "⌃↑"),
        make("Show this app's windows", "macwindow.on.rectangle", "⌃↓"),
        make("Desktop on the left", "arrow.left.square", "⌃←"),
        make("Desktop on the right", "arrow.right.square", "⌃→"),
        make("Show desktop", "menubar.dock.rectangle", "F11"),
        make("Emoji", "face.smiling", "⌃⌘Space"),
        make("Hide or show the Dock", "dock.rectangle", "⌥⌘D"),
        make("Screenshot whole screen", "camera", "⇧⌘3"),
        make("Copy area as picture", "camera.viewfinder", "⌃⇧⌘4"),
        make("Full screen", "arrow.up.left.and.arrow.down.right", "⌃⌘F"),
        make("Next window of this app", "macwindow", "⌘`"),
        make("Minimize window", "minus", "⌘M"),
        make("Hide app", "eye.slash", "⌘H"),
        make("Hide other apps", "eye.slash", "⌥⌘H"),
        make("Close window", "xmark", "⌘W"),
        make("Quit app", "power", "⌘Q"),
        make("Force quit an app", "exclamationmark.octagon", "⌥⌘Esc"),
        make("App settings", "gearshape", "⌘,"),
        make("New", "plus", "⌘N"),
        make("Open", "folder", "⌘O"),
        make("Save", "square.and.arrow.down", "⌘S"),
        make("Print", "printer", "⌘P"),
        make("Find", "magnifyingglass", "⌘F"),
        make("Undo", "arrow.uturn.backward", "⌘Z"),
        make("Redo", "arrow.uturn.forward", "⇧⌘Z"),
        make("Cut", "scissors", "⌘X"),
        make("Select all", "selection.pin.in.out", "⌘A"),
        make("Paste without formatting", "clipboard", "⌥⇧⌘V"),
        make("Enter", "return", "↩"),
        make("Delete backwards", "delete.left", "⌫"),
    ]

    private static func make(_ title: String, _ symbol: String, _ keys: String) -> Command {
        Command(title, symbol, .keys([KeyStroke(label: keys)!]))
    }

    /// Several shortcuts as one, pressed in order. Nothing if one of them is no shortcut.
    /// Its name says what it really presses.
    public static func sequence(_ commands: [Command]) -> Command? {
        var strokes: [KeyStroke] = []
        for command in commands {
            guard case .keys(let more) = command.action else { return nil }
            strokes += more
        }
        guard commands.count > 1 else { return nil }
        return Command(commands.map(\.title).joined(separator: " + "), commands[commands.count - 1].symbol, .keys(strokes))
    }

    /// "Write see you soon" asks for the words after the verb. A plain rule, because Apple's small model often misses it.
    public static func wordsToType(in wish: String) -> String? {
        let verbs: Set<String> = ["type", "write", "תכתוב", "תכתבי", "כתוב", "כתבי", "תרשום", "תרשמי", "רשום", "רשמי", "תקליד", "תקלידי", "הקלד", "הקלידי"]
        let parts = wish.trimmingCharacters(in: .whitespacesAndNewlines).split(maxSplits: 1, whereSeparator: \.isWhitespace)
        guard parts.count == 2, verbs.contains(parts[0].lowercased().trimmingCharacters(in: .punctuationCharacters)) else { return nil }
        let text = parts[1].trimmingCharacters(in: CharacterSet(charactersIn: " \"“”"))
        return text.isEmpty ? nil : text
    }
}

extension KeyStroke {
    /// The shortcut someone spells out in a sentence: "press command shift K" or "⌘K please".
    /// Needs a modifier, or the "a" in "open a file" would count.
    public init?(spelledIn sentence: String) {
        let words = sentence.split { $0.isWhitespace || $0 == "," }.map(String.init)
        for size in stride(from: min(9, words.count), through: 1, by: -1) {
            for start in 0...(words.count - size) {
                let part = words[start..<start + size].filter { !["and", "plus"].contains($0.lowercased()) }.joined(separator: " ")
                guard let stroke = KeyStroke(label: part), !stroke.modifiers.isEmpty else { continue }
                self = stroke
                return
            }
        }
        return nil
    }
}
