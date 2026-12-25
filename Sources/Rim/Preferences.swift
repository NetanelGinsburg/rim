import CoreGraphics
import Foundation
import RimCore

/// The key that wakes Rim while it is held.
enum HoldKey: String, CaseIterable {
    case rightCommand, rightOption, fn

    var name: String {
        switch self {
        case .rightCommand: "right ⌘"
        case .rightOption: "right ⌥"
        case .fn: "fn"
        }
    }

    /// The bit macOS sets for this key alone, not for its twin on the left.
    var flag: UInt64 {
        switch self {
        case .rightCommand: 0x10
        case .rightOption: 0x40
        case .fn: CGEventFlags.maskSecondaryFn.rawValue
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

    @ObservationIgnored var onChange: () -> Void = {}
    private let defaults: UserDefaults?

    /// Without defaults nothing is saved, for screenshots.
    init(defaults: UserDefaults?) {
        self.defaults = defaults
        holdKey = defaults?.string(forKey: "holdKey").flatMap(HoldKey.init) ?? .rightCommand
        haptics = defaults?.string(forKey: "haptics").flatMap(HapticStrength.init) ?? .strong
        let saved = defaults?.object(forKey: "edge") as? Double ?? PadEngine.standardEdge
        edge = min(max(saved, PadEngine.edgeRange.lowerBound), PadEngine.edgeRange.upperBound)
        showsNotch = defaults?.object(forKey: "showsNotch") as? Bool ?? true
    }

    private func save(_ value: Any, _ key: String) {
        defaults?.set(value, forKey: key)
        onChange()
    }
}
