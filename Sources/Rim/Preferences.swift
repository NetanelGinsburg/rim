import CoreGraphics
import Foundation
import RimCore

/// The key that wakes Rim while it is held.
enum HoldKey: String, CaseIterable {
    case rightCommand, rightOption, rightShift
    case fn, leftControl, leftOption, leftCommand
    case controlOption, controlCommand, optionCommand

    /// Easy to reach and rarely part of a shortcut.
    static let quiet: [HoldKey] = [.fn, .rightCommand, .rightOption, .rightShift]
    /// Every shortcut with this key wakes Rim for a moment too.
    static let busy: [HoldKey] = [.leftControl, .leftOption, .leftCommand]
    /// Both sides of the keyboard count.
    static let pairs: [HoldKey] = [.controlOption, .controlCommand, .optionCommand]

    var name: String {
        switch self {
        case .rightCommand: "right ⌘"
        case .rightOption: "right ⌥"
        case .rightShift: "right ⇧"
        case .fn: "fn"
        case .leftControl: "left ⌃"
        case .leftOption: "left ⌥"
        case .leftCommand: "left ⌘"
        case .controlOption: "⌃⌥"
        case .controlCommand: "⌃⌘"
        case .optionCommand: "⌥⌘"
        }
    }

    func isHeld(in flags: UInt64) -> Bool { flags & flag == flag }

    /// The bits macOS sets while it is down. A single key has one of its own, different from its twin on the other side.
    private var flag: UInt64 {
        switch self {
        case .rightCommand: 0x10
        case .rightOption: 0x40
        case .rightShift: 0x4
        case .fn: CGEventFlags.maskSecondaryFn.rawValue
        case .leftControl: 0x1
        case .leftOption: 0x20
        case .leftCommand: 0x8
        case .controlOption: CGEventFlags([.maskControl, .maskAlternate]).rawValue
        case .controlCommand: CGEventFlags([.maskControl, .maskCommand]).rawValue
        case .optionCommand: CGEventFlags([.maskAlternate, .maskCommand]).rawValue
        }
    }
}

@MainActor @Observable
final class Preferences {
    var holdKey: HoldKey { didSet { save(holdKey.rawValue, "holdKey") } }
    var haptics: HapticStrength { didSet { save(haptics.rawValue, "haptics") } }
    /// Millimetres.
    var edge: Double { didSet { save(edge, "edge") } }
    var showsNotch: Bool { didSet { save(showsNotch, "showsNotch") } }
    /// What the slides do, at the edges of the screen. Off until the user turns it on.
    var showsEdges: Bool { didSet { save(showsEdges, "showsEdges") } }
    var speed: SlideSpeed { didSet { save(speed.rawValue, "speed") } }
    /// Without it, the middle stays a normal trackpad.
    var drawsShapes: Bool { didSet { save(drawsShapes, "drawsShapes") } }
    /// Apps where Rim does nothing, such as games. Bundle identifiers.
    var ignoredApps: [String] { didSet { save(ignoredApps, "ignoredApps") } }
    /// Off until the user turns it on.
    var allowsAgents: Bool { didSet { save(allowsAgents, "allowsAgents") } }

    /// When Rim was first used on this Mac. It stays on this Mac.
    @ObservationIgnored let firstUse: Date
    @ObservationIgnored private var lastSupportInvite: Date?
    /// Set by "Don't ask again".
    @ObservationIgnored var neverAsksForSupport: Bool { didSet { save(neverAsksForSupport, "neverAsksForSupport") } }

    /// True when it's time to ask. Asking counts as shown.
    func takeSupportInvite(now: Date = .now) -> Bool {
        guard !neverAsksForSupport, SupportInvite.isDue(firstUse: firstUse, lastAsked: lastSupportInvite, now: now) else { return false }
        lastSupportInvite = now
        defaults?.set(now, forKey: "lastSupportInvite")
        return true
    }

    @ObservationIgnored var onChange: () -> Void = {}
    private let defaults: UserDefaults?

    /// Without defaults nothing is saved, for screenshots.
    init(defaults: UserDefaults?) {
        self.defaults = defaults
        lastSupportInvite = defaults?.object(forKey: "lastSupportInvite") as? Date
        neverAsksForSupport = defaults?.bool(forKey: "neverAsksForSupport") ?? false
        var isNew = true
        if let saved = defaults?.object(forKey: "firstUse") as? Date {
            firstUse = saved
            isNew = false
        } else {
            // Versions before this one didn't note the day. Their folder was made on the first launch.
            let folder = defaults == nil ? nil : URL.applicationSupportDirectory.appending(path: "Rim")
            let made = (try? folder?.resourceValues(forKeys: [.creationDateKey]))?.creationDate
            firstUse = made ?? .now
            isNew = made == nil
            defaults?.set(firstUse, forKey: "firstUse")
        }
        if let saved = defaults?.string(forKey: "holdKey").flatMap(HoldKey.init) {
            holdKey = saved
        } else {
            // It was right ⌘ until 0.5. People who are used to that keep it.
            let key: HoldKey = isNew ? .fn : .rightCommand
            holdKey = key
            defaults?.set(key.rawValue, forKey: "holdKey")
        }
        haptics = defaults?.string(forKey: "haptics").flatMap(HapticStrength.init) ?? .strong
        let saved = defaults?.object(forKey: "edge") as? Double ?? PadEngine.standardEdge
        edge = min(max(saved, PadEngine.edgeRange.lowerBound), PadEngine.edgeRange.upperBound)
        allowsAgents = defaults?.bool(forKey: "allowsAgents") ?? false
        showsEdges = defaults?.bool(forKey: "showsEdges") ?? false
        speed = defaults?.string(forKey: "speed").flatMap(SlideSpeed.init) ?? .normal
        drawsShapes = defaults?.object(forKey: "drawsShapes") as? Bool ?? true
        ignoredApps = defaults?.stringArray(forKey: "ignoredApps") ?? []
        showsNotch = defaults?.object(forKey: "showsNotch") as? Bool ?? true
    }

    private func save(_ value: Any, _ key: String) {
        defaults?.set(value, forKey: key)
        onChange()
    }
}
