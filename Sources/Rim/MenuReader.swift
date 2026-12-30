import AppKit
import RimCore

/// Reads the shortcuts an open app shows in its own menus.
enum MenuReader {
    static func commands(of pid: pid_t) async -> [Command] {
        let app = AXUIElementCreateApplication(pid)
        AXUIElementSetMessagingTimeout(app, 1)
        guard let bar = attribute(app, "AXMenuBar"), CFGetTypeID(bar) == AXUIElementGetTypeID() else { return [] }
        var found: [Command] = []
        var seen: Set<String> = []
        // The first menu is Apple's. The second (Hide, Quit…) is the least useful here, so it goes last.
        let menus = children(bar as! AXUIElement).dropFirst()
        for menu in menus.dropFirst() + menus.prefix(1) { collect(menu, depth: 0, &found, &seen) }
        return found
    }

    private static func collect(_ element: AXUIElement, depth: Int, _ found: inout [Command], _ seen: inout Set<String>) {
        guard depth < 5, !Task.isCancelled else { return }
        for child in children(element) {
            let title = clean(attribute(child, "AXTitle") as? String ?? "")
            if title == "Services" { continue }
            if let stroke = shortcut(of: child), !title.isEmpty, seen.insert(title).inserted {
                found.append(Command(title, SymbolGuess.symbol(for: title), .keys([stroke])))
            }
            collect(child, depth: depth + 1, &found, &seen)
        }
    }

    private static func shortcut(of item: AXUIElement) -> KeyStroke? {
        let flags = attribute(item, "AXMenuItemCmdModifiers") as? Int ?? 0
        guard flags & 16 == 0 else { return nil } // needs the globe key
        var modifiers: KeyStroke.Modifiers = flags & 8 == 0 ? .command : []
        if flags & 1 != 0 { modifiers.insert(.shift) }
        if flags & 2 != 0 { modifiers.insert(.option) }
        if flags & 4 != 0 { modifiers.insert(.control) }

        if let code = attribute(item, "AXMenuItemCmdVirtualKey") as? Int, let raw = UInt16(exactly: code) {
            let key = KeyStroke.Key(rawValue: raw)
            return key.label.hasPrefix("Key") ? nil : KeyStroke(key, modifiers)
        }
        guard let character = attribute(item, "AXMenuItemCmdChar") as? String, !character.isEmpty else { return nil }
        // Menus write zoom in as ⌘+, which is the = key.
        if character == "+" { return KeyStroke(.equal, modifiers) }
        let shifted = ["?": "/", ":": ";", "{": "[", "}": "]", "<": ",", ">": ".", "_": "-", "|": "\\", "\"": "'", "~": "`"]
        if let plain = shifted[character], let key = KeyStroke.Key(label: plain) {
            return KeyStroke(key, modifiers.union(.shift))
        }
        return KeyStroke.Key(label: character).map { KeyStroke($0, modifiers) }
    }

    private static func clean(_ title: String) -> String {
        let hidden = CharacterSet(charactersIn: "\u{200E}\u{200F}…").union(.whitespaces)
        var title = title.trimmingCharacters(in: hidden)
        if title.hasSuffix("...") { title.removeLast(3) }
        return title
    }

    private static func attribute(_ element: AXUIElement, _ name: String) -> CFTypeRef? {
        var value: CFTypeRef?
        return AXUIElementCopyAttributeValue(element, name as CFString, &value) == .success ? value : nil
    }

    private static func children(_ element: AXUIElement) -> [AXUIElement] {
        attribute(element, "AXChildren") as? [AXUIElement] ?? []
    }
}

/// A fitting picture for a menu command. The user can change it.
enum SymbolGuess {
    private static let words: [(String, String)] = [
        ("upload", "arrow.up.circle"), ("verify", "checkmark.circle"), ("compile", "checkmark.circle"), ("format", "text.alignleft"),
        ("comment", "text.bubble"), ("monitor", "waveform"), ("plotter", "chart.xyaxis.line"), ("library", "books.vertical"),
        ("board", "cpu"), ("boards", "cpu"), ("run", "play.circle"), ("debug", "ladybug"), ("list", "list.bullet"), ("heading", "textformat"),
        ("bold", "bold"), ("italic", "italic"), ("link", "link"), ("layer", "square.3.layers.3d"), ("home", "house"),
        ("move", "arrow.up.and.down.and.arrow.left.and.right"), ("scale", "arrow.up.left.and.arrow.down.right"), ("hide", "eye.slash"),
        ("text", "textformat"), ("developer", "hammer"), ("wire", "point.topleft.down.to.point.bottomright.curvepath"),
        ("screenshot", "camera.viewfinder"), ("reopen", "arrow.counterclockwise"), ("reload", "arrow.clockwise"),
        ("refresh", "arrow.clockwise"), ("undo", "arrow.uturn.backward"), ("redo", "arrow.uturn.forward"),
        ("zoom in", "plus.magnifyingglass"), ("zoom out", "minus.magnifyingglass"),
        ("previous", "chevron.left"), ("next", "chevron.right"), ("back", "chevron.left"), ("forward", "chevron.right"),
        ("smaller", "textformat.size.smaller"), ("bigger", "textformat.size.larger"), ("find", "magnifyingglass"),
        ("search", "magnifyingglass"), ("bookmark", "bookmark"), ("download", "arrow.down.circle"),
        ("delete", "trash"), ("remove", "trash"), ("duplicate", "plus.square.on.square"), ("copy", "doc.on.doc"),
        ("paste", "clipboard"), ("cut", "scissors"), ("save", "square.and.arrow.down"), ("export", "square.and.arrow.up"),
        ("share", "square.and.arrow.up"), ("print", "printer"), ("open", "folder"), ("folder", "folder"),
        ("photo", "photo"), ("image", "photo"), ("call", "phone"), ("chat", "bubble.left"), ("message", "bubble.left"),
        ("sidebar", "sidebar.left"), ("full screen", "arrow.up.left.and.arrow.down.right"), ("window", "macwindow"),
        ("play", "play"), ("rotate", "rotate.right"), ("lock", "lock"), ("mute", "speaker.slash"), ("group", "square.on.square"),
        ("settings", "gearshape"), ("unread", "envelope.badge"), ("approve", "checkmark"), ("stop", "stop.circle"), ("render", "sparkles"), ("close", "xmark"), ("new", "plus"), ("add", "plus"), ("tab", "square.on.square"),
    ]

    static func symbol(for title: String) -> String {
        // Whole words, or "Finder" would look like "find".
        let title = " " + title.lowercased().split { !$0.isLetter && !$0.isNumber }.joined(separator: " ") + " "
        return words.first { title.contains(" \($0.0) ") || title.contains(" \($0.0)s ") }?.1 ?? "command"
    }

    static let gallery: [String] = {
        let extra = [
            "star", "heart", "flag", "bolt", "pencil", "square.and.pencil", "eye", "list.bullet", "square.grid.2x2",
            "calendar", "envelope", "globe", "link", "mic", "video", "record.circle", "stop.circle", "checkmark",
            "arrow.up", "arrow.down", "square.3.layers.3d", "cube", "wrench.and.screwdriver", "paintbrush", "terminal",
            "sparkles", "note.text", "music.note", "rectangle.lefthalf.filled", "rectangle.righthalf.filled", "command",
        ]
        var seen: Set<String> = []
        return (extra + words.map(\.1)).filter { seen.insert($0).inserted }
    }()
}
