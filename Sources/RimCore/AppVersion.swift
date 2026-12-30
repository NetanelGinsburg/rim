/// A version such as 0.5 or 1.2.1. Missing numbers count as zero, so 1.0 and 1 are the same.
public struct AppVersion: Comparable, Sendable, CustomStringConvertible {
    public let description: String
    private let numbers: [Int]

    public init?(_ text: String) {
        let parts = text.split(separator: ".", omittingEmptySubsequences: false).map { Int($0) }
        guard (1...4).contains(parts.count), parts.allSatisfy({ $0.map { $0 >= 0 } ?? false }) else { return nil }
        numbers = parts.compactMap(\.self) + Array(repeating: 0, count: 4 - parts.count)
        description = text
    }

    public static func == (a: Self, b: Self) -> Bool { a.numbers == b.numbers }
    public static func < (a: Self, b: Self) -> Bool { a.numbers.lexicographicallyPrecedes(b.numbers) }
}
