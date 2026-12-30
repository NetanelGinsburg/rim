import Foundation

// The pads Rim starts with. Shortcuts come from each app's own menus or its maker's documentation (2026-12-25);
// docs/presets.md says why each control was chosen.

extension PadLibrary {
    public static let standard = PadLibrary(everyday: .everyday, pads: [.browser, .claude, .bambuStudio, .whatsApp, .spotify])
}

extension EdgeControl {
    static let undo = EdgeControl.steps(StepControl(
        "Undo and redo",
        back: Command("Undo", "arrow.uturn.backward", .key(.z, .command)),
        forward: Command("Redo", "arrow.uturn.forward", .key(.z, [.command, .shift])),
        spacing: 6))
    static let zoom = EdgeControl.steps(StepControl(
        "Zoom",
        back: Command("Zoom out", "minus.magnifyingglass", .key(.minus, .command)),
        forward: Command("Zoom in", "plus.magnifyingglass", .key(.equal, .command)),
        spacing: 6))
    static let tabs = EdgeControl.steps(StepControl(
        "Tabs",
        back: Command("Previous tab", "chevron.left", .key(.tab, [.control, .shift])),
        forward: Command("Next tab", "chevron.right", .key(.tab, .control)),
        spacing: 8))
    static let pages = EdgeControl.steps(StepControl(
        "Back and forward",
        back: Command("Back", "arrow.left", .key(.leftBracket, .command)),
        forward: Command("Forward", "arrow.right", .key(.rightBracket, .command)),
        spacing: 9))
    static let chats = EdgeControl.steps(StepControl(
        "Chats",
        back: Command("Previous chat", "chevron.left", .key(.leftBracket, [.command, .shift])),
        forward: Command("Next chat", "chevron.right", .key(.rightBracket, [.command, .shift])),
        spacing: 9))
    static let layers = EdgeControl.steps(StepControl(
        "Layers",
        back: Command("Layer down", "square.3.layers.3d.down.right", .key(.down)),
        forward: Command("Layer up", "square.3.layers.3d", .key(.up)),
        spacing: 2.5))

    /// The arrow keys move through a video in browsers and most players. YouTube goes 5 seconds at a time.
    static let video = EdgeControl.steps(StepControl(
        "Move through video",
        back: Command("Rewind", "backward", .key(.left)),
        forward: Command("Skip ahead", "forward", .key(.right)),
        spacing: 5))

    static let song = EdgeControl.steps(StepControl(
        "Move through the song",
        back: Command("Rewind", "backward", .key(.left, [.command, .shift])),
        forward: Command("Skip ahead", "forward", .key(.right, [.command, .shift])),
        spacing: 6))
    static let spotifyVolume = EdgeControl.steps(StepControl(
        "Spotify’s volume",
        back: Command("Quieter", "speaker.wave.1", .key(.down, .command)),
        forward: Command("Louder", "speaker.wave.3", .key(.up, .command)),
        spacing: 6))
    static let spotifyPages = EdgeControl.steps(StepControl(
        "Back and forward",
        back: Command("Back", "arrow.left", .key(.left, [.command, .option])),
        forward: Command("Forward", "arrow.right", .key(.right, [.command, .option])),
        spacing: 9))

    /// Ready-made choices, in the order they are offered.
    public static let choices: [EdgeControl] = [.undo, .zoom, .video, .apps, .tabs, .pages, .chats, .layers]

    public var title: String {
        switch self {
        case .steps(let control): control.title
        case .apps: "Switch apps"
        case .off: "Nothing"
        }
    }
}

extension Command {
    static let screenshot = Command("Screenshot", "camera.viewfinder", .key(.four, [.command, .shift]))
    static let snapAndPaste = Command("Snap & paste", "camera.viewfinder", .screenshotAndPaste)
    static let record = Command("Record", "record.circle", .key(.five, [.command, .shift]))
    static let leftHalf = Command("Left half", "rectangle.lefthalf.filled", .windowLeft)
    static let rightHalf = Command("Right half", "rectangle.righthalf.filled", .windowRight)
    static let sleepDisplay = Command("Turn off display", "moon", .sleepDisplay)
    public static func typing(_ text: String) -> Command { Command("Type “\(text)”", "character.cursor.ibeam", .type(text)) }
    static let copyLink = Command("Copy link", "link", .keys([
        KeyStroke(.l, .command), KeyStroke(.c, .command), KeyStroke(.escape),
    ]))

    /// Work in every app.
    public static let everywhere: [Command] = [
        .screenshot, .snapAndPaste, .record, .leftHalf, .rightHalf,
        Command("Copy", "doc.on.doc", .key(.c, .command)),
        Command("Paste", "clipboard", .key(.v, .command)),
        Command("Stop", "stop.circle", .key(.escape)),
        .sleepDisplay,
    ]
}

extension Pad {
    public static let everyday = Pad(
        id: "everyday", name: "Everyday", apps: [],
        left: .undo, right: .zoom, bottom: .video,
        buttons: [.screenshot, .record, .leftHalf, .rightHalf])

    public static let browser = Pad(
        id: "browser", name: "Browser", apps: ["com.google.Chrome", "com.brave.Browser", "com.apple.Safari"],
        left: .pages, right: .zoom, bottom: .video,
        buttons: [
            Command("New tab", "plus", .key(.t, .command)),
            Command("Close tab", "xmark", .key(.w, .command)),
            Command("Reopen tab", "arrow.counterclockwise", .key(.t, [.command, .shift])),
            .copyLink,
        ])

    public static let claude = Pad(
        id: "claude", name: "Claude", apps: ["com.anthropic.claudefordesktop"],
        left: .undo, right: .zoom, bottom: .chats,
        buttons: [
            Command("Approve", "checkmark", .key(.returnKey, .command)),
            Command("Next waiting", "bell", .key(.j, [.command, .shift])),
            .screenshot,
            Command("Stop", "stop.circle", .key(.escape)),
        ])

    /// The buttons follow the order of a print: place it, spread the parts out, slice, print.
    public static let bambuStudio = Pad(
        id: "bambu-studio", name: "Bambu Studio", apps: ["com.bambulab.bambu-studio"],
        left: .undo, right: .layers, bottom: .apps,
        buttons: [
            Command("Lay flat", "arrow.down.to.line", .key(.f)),
            Command("Arrange", "square.grid.2x2", .key(.a)),
            Command("Slice", "square.3.layers.3d", .key(.r, .command)),
            Command("Print", "printer", .key(.g, [.command, .shift])),
        ])

    public static let whatsApp = Pad(
        id: "whatsapp", name: "WhatsApp", apps: ["net.whatsapp.WhatsApp"],
        left: .undo, right: .zoom, bottom: .chats,
        buttons: [
            Command("Search", "magnifyingglass", .key(.f, .command)),
            Command("Mark unread", "envelope.badge", .key(.u, [.command, .shift])),
            Command("Send photo", "photo", .key(.p, [.control, .shift])),
            .snapAndPaste,
        ])

    public static let spotify = Pad(
        id: "spotify", name: "Spotify", apps: ["com.spotify.client"],
        left: .spotifyPages, right: .spotifyVolume, bottom: .song,
        buttons: [
            Command("Search", "magnifyingglass", .key(.l, .command)),
            Command("Like", "heart", .key(.b, [.option, .shift])),
            Command("Shuffle", "shuffle", .key(.s, .command)),
            Command("Repeat", "repeat", .key(.r, .command)),
        ])
}
