import Foundation

extension PadLibrary {
    /// Gives the new starting pads to people who never changed the old ones. A pad someone edited stays as it is.
    public mutating func updateUntouchedPads() {
        if defaults < 1 {
            // Until 0.5 the bottom edge switched apps, and tabs in a browser.
            var old = Pad.everyday
            old.bottom = .apps
            if everyday == old { everyday = .everyday }
            if let index = pads.firstIndex(where: { $0.id == Pad.browser.id }) {
                old = .browser
                old.bottom = .tabs
                old.apps = pads[index].apps
                if pads[index] == old { pads[index].bottom = .video }
            }
            defaults = 1
        }
        for old in Self.version3 {
            guard let index = pads.firstIndex(where: { $0.id == old.id }), let new = Self.standard[old.id] else { continue }
            var current = pads[index]
            let apps = current.apps // a pad used for more apps still has untouched controls
            current.apps = old.apps
            guard current == old else { continue }
            pads[index] = new
            pads[index].apps = apps
        }
    }

    /// As they were in Rim 0.3.
    static let version3: [Pad] = [
        Pad(id: "browser", name: "Browser", apps: Pad.browser.apps, left: .undo, right: .zoom, bottom: .tabs, buttons: [
            Command("New tab", "plus", .key(.t, .command)),
            Command("Reopen tab", "arrow.counterclockwise", .key(.t, [.command, .shift])),
            .copyLink, .screenshot,
        ]),
        Pad(id: "claude", name: "Claude", apps: Pad.claude.apps, left: .undo, right: .zoom, bottom: .chats, buttons: [
            Command("New chat", "square.and.pencil", .key(.n, .command)),
            Command("Search", "magnifyingglass", .key(.k, [.command, .shift])),
            .snapAndPaste,
            Command("Stop", "stop.circle", .key(.escape)),
        ]),
        Pad(id: "bambu-studio", name: "Bambu Studio", apps: Pad.bambuStudio.apps, left: .undo, right: .layers, bottom: .apps, buttons: [
            Command("Slice", "square.3.layers.3d", .key(.r, .command)),
            Command("Arrange", "square.grid.2x2", .key(.a)),
            Command("Rotate", "rotate.3d", .key(.r)),
            Command("Lay flat", "arrow.down.to.line", .key(.f)),
        ]),
        Pad(id: "whatsapp", name: "WhatsApp", apps: Pad.whatsApp.apps, left: .undo, right: .zoom, bottom: .chats, buttons: [
            Command("New chat", "square.and.pencil", .key(.n, .command)),
            Command("Search", "magnifyingglass", .key(.f, .command)),
            Command("Send photo", "photo", .key(.p, [.control, .shift])),
            .snapAndPaste,
        ]),
    ]
}
