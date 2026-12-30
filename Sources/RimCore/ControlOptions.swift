import Foundation

/// Everything worth offering for one app, the best first. The user decides what goes on the pad.
public struct ControlOptions: Equatable, Sendable {
    public struct Button: Hashable, Sendable, Identifiable {
        public var command: Command
        /// Why it's worth having, or where it was found.
        public var why: String
        public var isInMenu: Bool
        public var id: Action { command.action }
    }

    public struct Slide: Hashable, Sendable, Identifiable {
        public var control: EdgeControl
        public var isInMenu: Bool
        public var id: EdgeControl { control }
    }

    public var buttons: [Button]
    public var slides: [Slide]
    public var left: EdgeControl
    public var right: EdgeControl
    public var bottom: EdgeControl

    public static let maxButtons = 18

    /// - Parameter picks: names an AI put first, the best first, with its reasons.
    /// - Parameter slidePicks: titles of the slides an AI put first, the best first.
    /// - Parameter pad: what the user has now. It stays on offer.
    public init(
        _ found: [FoundShortcut], picks: [(name: String, why: String)] = [], slides extra: [PadProposal.Slide] = [], slidePicks: [String] = [],
        pages: Int, pad: Pad, isForDevelopers: Bool = false, symbol: (String) -> String
    ) {
        let ranks = Dictionary(picks.enumerated().map { (ShortcutList.plain($1.name), $0) }) { first, _ in first }
        func score(_ item: FoundShortcut) -> Double {
            // Lists of shortcuts name everything, so being on them says less than what the app is for.
            var score = Double(item.pages) / Double(max(pages, 1)) * 3
            if let rank = ranks[ShortcutList.plain(item.name)] { score += 5 - Double(rank) * 0.4 }
            if Self.isEverydayWork(item.name) { score -= 3 }
            return score
        }
        var seen: Set<Action> = [], names: Set<String> = []
        let worthwhile: [(item: FoundShortcut, score: Double)] = found
            .filter { Self.isWorthAButton($0) && (isForDevelopers || !Self.isForDevelopers($0.name)) }.map { ($0, score($0)) }
        var offered: [(button: Button, score: Double)] = worthwhile.compactMap { item, score in
            let title = Self.short(item.name)
            let command = Command(title, symbol(item.name), .keys([item.stroke]))
            let reason = picks.first { ShortcutList.plain($0.name) == ShortcutList.plain(item.name) }?.why ?? ""
            let why = !reason.isEmpty ? reason : item.pages > 0 ? "Listed on \(item.pages) of \(pages) websites" : "In the app's menus"
            return (Button(command: command, why: why, isInMenu: item.isInMenu), score)
        }
        // Buttons made for this app were chosen with care, by the user or by Rim.
        // An earlier search may have put something odd on the pad. That gets no head start.
        for command in Self.chosenWithCare(pad, isForDevelopers: isForDevelopers) {
            let same = offered.firstIndex { $0.button.command.action == command.action }
            let score = 3 + (ranks[ShortcutList.plain(command.title)].map { 5 - Double($0) * 0.4 } ?? 0)
            let button = Button(command: command, why: pad.buttons.contains(command) ? "On your pad now" : "Suggested by Rim", isInMenu: true)
            if let same { offered[same] = (button, max(score, offered[same].score + 1)) } else { offered.append((button, score)) }
        }
        // Sorting keeps the order of equals.
        var best = offered.sorted { $0.score > $1.score }.map(\.button)
            .filter { seen.insert($0.command.action).inserted && names.insert(ShortcutList.plain($0.command.title)).inserted }
        best = Array(best.prefix(Self.maxButtons))
        buttons = best + pad.buttons.filter { command in !best.contains { $0.command.action == command.action } }
            .map { Button(command: $0, why: "On your pad now", isInMenu: true) }

        let ranked = Self.rankedSlides(found, extra: extra, picks: slidePicks, pages: pages, pad: pad, symbol: symbol)
        slides = ranked.map(\.slide)
        // Things that lie side by side, such as tabs or time, go on the bottom edge. Amounts go up and down.
        let worth = ranked.filter { $0.score > 0 }
        let sideways = worth.first { $0.topic.isSideways }
        let below = sideways?.slide.control ?? pad.bottom
        func upright(_ item: (slide: Slide, topic: Topic, score: Double)) -> Double { item.score - (item.topic.isSideways ? 2 : 0) }
        let sides = (worth.sorted { upright($0) > upright($1) } + ranked.filter { $0.score == 0 }).filter { $0.slide.control != below }.prefix(2)
        // Zoom and other amounts are on the right, where the hand expects them.
        let isAmountFirst = sides.first.map { $0.topic == .zoom || $0.topic == .size } ?? false
        let controls = isAmountFirst ? sides.reversed().map(\.slide.control) : sides.map(\.slide.control)
        left = controls.first ?? pad.left
        right = controls.count > 1 ? controls[1] : .off
        bottom = below
    }

    /// The pad's own buttons, and those Rim comes with for this app.
    public static func chosenWithCare(_ pad: Pad, isForDevelopers: Bool = false) -> [Command] {
        let rims = PadLibrary.standard[pad.id].map { $0.id == Pad.everyday.id ? [] : $0.buttons } ?? []
        return rims.filter { !Pad.everyday.buttons.contains($0) } + pad.buttons.filter { command in
            !rims.contains(command) && !Pad.everyday.buttons.contains(command) && !isEverydayWork(command.title)
                && (isForDevelopers || !Self.isForDevelopers(command.title))
        }
    }

    // MARK: Slides

    /// What a slide is about. Two slides about the same thing are one too many.
    enum Topic: Hashable {
        case time, track, tabs, chats, dates, pages, history, layers, brush, undo, zoom, size, move, other(String)

        var isSideways: Bool {
            switch self {
            case .time, .track, .tabs, .chats, .dates, .pages, .history, .move: true
            case .layers, .brush, .undo, .zoom, .size, .other: false
            }
        }

        /// How well it suits sliding in any app, before anything is known about this one.
        var value: Double {
            switch self {
            case .time: 5
            case .tabs, .chats, .dates, .brush, .layers: 4
            case .track, .pages: 3.5
            case .history, .zoom: 3
            case .undo, .size, .move: 2
            case .other: 1
            }
        }

        init(_ title: String, _ back: String, _ forward: String) {
            let words = Set("\(title) \(back) \(forward)".lowercased().split { !$0.isLetter }.map(String.init))
            func has(_ list: String...) -> Bool { !words.isDisjoint(with: list) }
            self = if has("frame", "frames", "seek", "scrub", "playhead", "video", "second", "seconds", "rewind", "timeline") { .time }
                else if has("tab", "tabs") { .tabs }
                else if has("chat", "chats", "conversation", "conversations", "channel", "channels", "message", "messages", "session", "email", "mail", "thread") { .chats }
                else if has("day", "days", "week", "weeks", "month", "months", "date") { .dates }
                else if has("track", "tracks", "song", "songs", "episode") { .track }
                else if has("layer", "layers") { .layers }
                else if has("brush") { .brush }
                else if has("undo") { .undo }
                else if has("zoom") { .zoom }
                else if has("smaller", "bigger", "size", "larger", "decrease", "increase") { .size }
                else if has("page", "pages", "slide", "slides", "photo", "photos", "image", "note", "notes", "clip", "clips", "document", "marker", "edit") { .pages }
                else if has("back"), has("forward") { .history }
                else if has("previous", "next") { .move }
                else { .other(title.lowercased()) }
        }
    }

    static func rankedSlides(
        _ found: [FoundShortcut], extra: [PadProposal.Slide], picks: [String], pages: Int, pad: Pad, symbol: (String) -> String
    ) -> [(slide: Slide, topic: Topic, score: Double)] {
        let menu = Set(found.filter(\.isInMenu).map(\.stroke))
        let listed = Dictionary(found.map { ($0.stroke, $0.pages) }) { max($0, $1) }
        let commands = found.filter { !PadProposal.isRisky($0.name, $0.stroke) }.map { Command($0.name, symbol($0.name), .keys([$0.stroke])) }
        var all: [(slide: Slide, topic: Topic, score: Double)] = []

        func add(_ control: EdgeControl, _ isInMenu: Bool, _ bonus: Double) {
            guard case .steps(let steps) = control else { return }
            let topic = Topic(steps.title, steps.back.title, steps.forward.title)
            let pick = picks.firstIndex { ShortcutList.plain($0) == ShortcutList.plain(steps.title) }
            all.append((Slide(control: control, isInMenu: isInMenu), topic, topic.value + bonus + (pick.map { 4 - Double($0) } ?? 0)))
        }
        for pair in extra + PadProposal.slides(in: commands) {
            guard let back = KeyStroke(label: pair.back.keys), let forward = KeyStroke(label: pair.forward.keys), back != forward,
                  !PadProposal.isRisky(pair.back.name, back), !PadProposal.isRisky(pair.forward.name, forward),
                  Self.isWorthSliding(pair, back) else { continue }
            let steps = StepControl(
                pair.name, back: Command(Self.short(pair.back.name), symbol(pair.back.name), .keys([back])),
                forward: Command(Self.short(pair.forward.name), symbol(pair.forward.name), .keys([forward])), spacing: 7)
            let isInMenu = menu.contains(back) && menu.contains(forward)
            // Something Rim already knows gets its own clear name and pace.
            // The same keys can mean something else here: ⌘[ goes back in one app and moves text in another.
            let topic = Topic(steps.title, steps.back.title, steps.forward.title)
            let known = EdgeControl.choices.first { Self.keys($0) == [steps.back.action, steps.forward.action] && Self.topic($0) == topic }
            let share = Double(min(listed[back] ?? 0, listed[forward] ?? 0)) / Double(max(pages, 1))
            // macOS puts window tabs in every app's menus, also where nobody uses them.
            if topic == .tabs, share == 0, pages > 0, !extra.contains(pair) { continue }
            add(known ?? .steps(steps), isInMenu, share + (isInMenu ? 0.5 : 0) + (extra.contains(pair) ? 3 : 0))
        }
        // The pad's own slides count if they were made for this app. The everyday ones are only a fallback.
        for (own, usual) in [(pad.left, Pad.everyday.left), (pad.right, Pad.everyday.right), (pad.bottom, Pad.everyday.bottom)] where own != usual { add(own, true, 1) }
        // Rim's browser pad moves through video on purpose, although that is the everyday slide too.
        if pad.id == Pad.browser.id { add(.video, true, 5) }

        var topics: Set<Topic> = [], seen: Set<[Action]> = []
        // Sorting keeps the order of equals.
        all = all.sorted { $0.score > $1.score }.filter { item in
            guard let keys = Self.keys(item.slide.control), !topics.contains(item.topic), seen.insert(keys).inserted else { return false }
            return topics.insert(item.topic).inserted
        }
        for control in [pad.left, pad.right, pad.bottom, .undo, .zoom, .video, .apps] where control != .off {
            if all.contains(where: { $0.slide.control == control || $0.slide.control.title == control.title }) { continue }
            if let keys = Self.keys(control), !seen.insert(keys).inserted { continue }
            all.append((Slide(control: control, isInMenu: true), .other(control.title), 0))
        }
        return all
    }

    private static func topic(_ control: EdgeControl) -> Topic? {
        if case .steps(let steps) = control { Topic(steps.title, steps.back.title, steps.forward.title) } else { nil }
    }

    /// Moving between boxes or search results only helps for a moment.
    private static func isWorthSliding(_ pair: PadProposal.Slide, _ back: KeyStroke) -> Bool {
        if back.key == .tab, !back.modifiers.contains(.control) { return false }
        // Less of what? Without a word for it the slide can't be understood.
        if ShortcutList.plain(pair.back.name) == "decrease" { return false }
        let words = Set("\(pair.name) \(pair.back.name)".lowercased().split { !$0.isLetter }.map(String.init))
        return words.isDisjoint(with: ["find", "search", "cell", "field", "clickable", "item", "items", "match", "result", "indent", "outdent", "word", "heading"])
    }

    /// For the few people who build websites or apps, and a waste of a button for everyone else.
    static func isForDevelopers(_ name: String) -> Bool {
        let name = name.lowercased()
        return ["javascript", "console", "developer", "devtools", "dev tools", "view source", "page source", "source code", "inspect element", "web inspector", "debug", "report an issue",
                "report a problem", "report a bug", "send feedback", "task manager"].contains(where: name.contains)
    }

    private static func keys(_ control: EdgeControl) -> [Action]? {
        if case .steps(let steps) = control { [steps.back.action, steps.forward.action] } else { nil }
    }

    /// Whole words that fit under an icon on the trackpad.
    private static func short(_ name: String) -> String {
        var title = ""
        for word in name.split(separator: " ") {
            guard title.isEmpty || title.count + word.count < 24 else { break }
            title += (title.isEmpty ? "" : " ") + word
        }
        while let last = title.split(separator: " ").last, title.contains(" "), ["the", "a", "an", "of", "to", "in", "and", "for", "from", "with", "/", "&"].contains(last.lowercased()) {
            title = String(title.dropLast(last.count + 1))
        }
        return String(title.prefix(28))
    }

    /// Fingers know these by heart in every app, or the trackpad does them better.
    public static func isWorthAButton(_ item: FoundShortcut) -> Bool {
        guard !PadProposal.isRisky(item.name, item.stroke), item.stroke != KeyStroke(label: "⌘,") else { return false }
        let name = item.name.lowercased()
        let words = Set(name.split { !$0.isLetter }.map(String.init))
        let known = ["copy", "cut", "paste", "save", "save as", "select all", "quit", "exit", "close", "undo", "redo", "hide", "minimize",
                     "settings", "preferences", "page setup", "zoom in", "zoom out", "print", "cancel"]
        if known.contains(where: { name == $0 || name.hasPrefix($0 + " ") }), !["style", "link", "special", "code", "properties"].contains(where: words.contains) {
            // Only the usual key: ⌘P is Print nearly everywhere, but some apps give it their main job.
            if item.stroke.modifiers.contains(.command) || name == "cancel" { return false }
        }
        let never: Set<String> = ["volume", "brightness", "mute", "unmute", "play", "pause", "pan", "scroll", "cursor", "help", "quit"]
        return words.isDisjoint(with: never)
    }

    /// Useful, but no reason to give up one of four buttons.
    static func isEverydayWork(_ name: String) -> Bool {
        let name = name.lowercased()
        return ["find", "new", "create new", "open file", "open an", "open a ", "open existing", "open sketch", "open project", "open document", "replace", "search", "go to line",
                "zoom", "indent", "increase", "decrease", "full screen", "enter full", "toggle full", "previous", "next", "move left", "move right", "move up", "move down", "select ", "close", "use selection", "jump to selection", "show spelling",
                "check document", "stop", "exit", "home", "main window", "go to first", "go to last", "first tab", "last tab", "switch to last", "go to the next", "go to the previous", "go to next", "go to previous", "go back", "go forward", "back", "forward", "finish", "check spelling", "paste and match", "actual size", "always show"].contains(where: name.hasPrefix)
    }
}
