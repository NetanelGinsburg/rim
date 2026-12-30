import Foundation

public enum Action: Hashable, Codable, Sendable {
    /// Pressed one after the other.
    case keys([KeyStroke])
    /// Pick an area, then paste the picture into the app that was in front.
    case screenshotAndPaste
    case windowLeft, windowRight
    case openApp(bundleID: String)
    case type(String)
    case sleepDisplay

    static func key(_ key: KeyStroke.Key, _ modifiers: KeyStroke.Modifiers = []) -> Action {
        .keys([KeyStroke(key, modifiers)])
    }

    /// The shortcut behind it, if it is one.
    public var shortcut: String? {
        guard case .keys(let strokes) = self else { return nil }
        return strokes.map(\.label).joined(separator: "  ")
    }
}

/// An action with the name and picture it is shown with.
public struct Command: Hashable, Codable, Sendable {
    public var title: String
    public var symbol: String
    public var action: Action

    public init(_ title: String, _ symbol: String, _ action: Action) {
        self.title = title
        self.symbol = symbol
        self.action = action
    }
}

/// What sliding along an edge does.
public enum EdgeControl: Hashable, Codable, Sendable {
    case steps(StepControl)
    /// Slide to an open app, lift to switch to it.
    case apps
    case off
}

public struct StepControl: Hashable, Codable, Sendable {
    public static let spacingRange = 2.0...14.0

    public var title: String
    /// Down or left.
    public var back: Command
    /// Up or right.
    public var forward: Command
    /// Millimetres of finger movement for one step.
    public var spacing: Double

    public init(_ title: String, back: Command, forward: Command, spacing: Double) {
        self.title = title
        self.back = back
        self.forward = forward
        self.spacing = spacing
    }
}

public struct Pad: Hashable, Codable, Sendable, Identifiable {
    /// More than four are hard to hit without looking.
    public static let maxButtons = 4

    public let id: String
    public var name: String
    public var apps: [String] // bundle identifiers; empty for the everyday pad
    public var left: EdgeControl
    public var right: EdgeControl
    public var bottom: EdgeControl
    public var buttons: [Command]
}

public struct PadLibrary: Hashable, Codable, Sendable {
    public var everyday: Pad
    public var pads: [Pad]
    /// Work in every app.
    public var shapes = DrawnShape.standard
    /// Which starting pads this library has been offered, so a choice that looks like an old default isn't changed again.
    var defaults = 1

    public func pad(for bundleID: String?) -> Pad {
        guard let bundleID else { return everyday }
        return pads.first { $0.apps.contains(bundleID) } ?? everyday
    }

    public subscript(id: Pad.ID) -> Pad? {
        get { id == everyday.id ? everyday : pads.first { $0.id == id } }
        set {
            guard var newValue else { return }
            newValue.buttons = Array(newValue.buttons.prefix(Pad.maxButtons))
            if id == everyday.id {
                everyday = newValue
            } else if let index = pads.firstIndex(where: { $0.id == id }) {
                pads[index] = newValue
            }
        }
    }

    /// Starts as a copy of the everyday pad. An app that already has a pad keeps it.
    public mutating func addPad(for bundleID: String, name: String) -> Pad.ID {
        let current = pad(for: bundleID)
        guard current.id == everyday.id else { return current.id }
        var pad = everyday
        pad = Pad(
            id: UUID().uuidString, name: name, apps: [bundleID],
            left: pad.left, right: pad.right, bottom: pad.bottom, buttons: pad.buttons)
        pads.append(pad)
        return pad.id
    }

    /// An app belongs to one pad only.
    public mutating func move(app bundleID: String, to id: Pad.ID) {
        for index in pads.indices { pads[index].apps.removeAll { $0 == bundleID } }
        if let index = pads.firstIndex(where: { $0.id == id }) { pads[index].apps.append(bundleID) }
        pads.removeAll { $0.apps.isEmpty }
    }
}

extension PadLibrary {
    /// Files from before Rim 0.5 have no shapes.
    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        everyday = try values.decode(Pad.self, forKey: .everyday)
        pads = try values.decode([Pad].self, forKey: .pads)
        shapes = try values.decodeIfPresent([DrawnShape].self, forKey: .shapes) ?? DrawnShape.standard
        defaults = try values.decodeIfPresent(Int.self, forKey: .defaults) ?? 0
    }
}
