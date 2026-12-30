import Foundation

public struct KeyStroke: Hashable, Codable, Sendable {
    public struct Modifiers: OptionSet, Hashable, Codable, Sendable {
        public let rawValue: Int
        public init(rawValue: Int) { self.rawValue = rawValue }
        public static let command = Self(rawValue: 1)
        public static let shift = Self(rawValue: 2)
        public static let option = Self(rawValue: 4)
        public static let control = Self(rawValue: 8)
    }

    public var key: Key
    public var modifiers: Modifiers

    public init(_ key: Key, _ modifiers: Modifiers = []) {
        self.key = key
        self.modifiers = modifiers
    }

    /// The way Mac menus write it: ⌃⌥⇧⌘ and then the key.
    public var label: String {
        var text = ""
        if modifiers.contains(.control) { text += "⌃" }
        if modifiers.contains(.option) { text += "⌥" }
        if modifiers.contains(.shift) { text += "⇧" }
        if modifiers.contains(.command) { text += "⌘" }
        return text + key.label
    }

    /// What a bare key types. Needed because a Hebrew layout would turn A into ש.
    public var typedText: String? {
        guard modifiers.isSubset(of: .shift), key.label.count == 1, let scalar = key.label.unicodeScalars.first,
              scalar.isASCII else { return nil }
        guard modifiers.contains(.shift) else { return key.label.lowercased() }
        return scalar.properties.isAlphabetic ? key.label : nil
    }

    /// A physical key position, so shortcuts also work while typing in another language.
    public struct Key: RawRepresentable, Hashable, Codable, Sendable {
        public let rawValue: UInt16
        public init(rawValue: UInt16) { self.rawValue = rawValue }

        /// The key that has this character on a US keyboard.
        public init?(label: String) {
            guard let code = Self.codes[label.uppercased()] else { return nil }
            rawValue = code
        }

        public var label: String { Self.labels[rawValue] ?? "Key \(rawValue)" }
        public var isArrow: Bool { (123...126).contains(rawValue) }
        public var isFunctionKey: Bool { label.first == "F" && label.count > 1 }

        static let labels: [UInt16: String] = [
            0: "A", 1: "S", 2: "D", 3: "F", 4: "H", 5: "G", 6: "Z", 7: "X", 8: "C", 9: "V", 11: "B", 12: "Q",
            13: "W", 14: "E", 15: "R", 16: "Y", 17: "T", 18: "1", 19: "2", 20: "3", 21: "4", 22: "6", 23: "5",
            24: "=", 25: "9", 26: "7", 27: "-", 28: "8", 29: "0", 30: "]", 31: "O", 32: "U", 33: "[", 34: "I",
            35: "P", 36: "↩", 37: "L", 38: "J", 39: "'", 40: "K", 41: ";", 42: "\\", 43: ",", 44: "/", 45: "N",
            46: "M", 47: ".", 48: "Tab", 49: "Space", 50: "`", 51: "⌫", 53: "Esc", 115: "Home", 116: "Page Up",
            117: "⌦", 119: "End", 121: "Page Down", 123: "←", 124: "→", 125: "↓", 126: "↑",
            122: "F1", 120: "F2", 99: "F3", 118: "F4", 96: "F5", 97: "F6", 98: "F7", 100: "F8", 101: "F9",
            109: "F10", 103: "F11", 111: "F12",
        ]
        private static let codes = Dictionary(uniqueKeysWithValues: labels.map { ($1.uppercased(), $0) })

        public static let a = Key(rawValue: 0), f = Key(rawValue: 3), z = Key(rawValue: 6), c = Key(rawValue: 8)
        public static let v = Key(rawValue: 9), r = Key(rawValue: 15), t = Key(rawValue: 17), u = Key(rawValue: 32)
        public static let p = Key(rawValue: 35), l = Key(rawValue: 37), k = Key(rawValue: 40), n = Key(rawValue: 45)
        public static let g = Key(rawValue: 5), w = Key(rawValue: 13), j = Key(rawValue: 38), returnKey = Key(rawValue: 36)
        public static let b = Key(rawValue: 11), s = Key(rawValue: 1)
        public static let four = Key(rawValue: 21), five = Key(rawValue: 23)
        public static let equal = Key(rawValue: 24), minus = Key(rawValue: 27)
        public static let leftBracket = Key(rawValue: 33), rightBracket = Key(rawValue: 30)
        public static let tab = Key(rawValue: 48), escape = Key(rawValue: 53)
        public static let left = Key(rawValue: 123), right = Key(rawValue: 124)
        public static let down = Key(rawValue: 125), up = Key(rawValue: 126)
    }
}
