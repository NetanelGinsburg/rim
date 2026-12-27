import Foundation

/// The pads on disk. A file that can't be read is set aside, never overwritten.
public struct PadFile: Sendable {
    let url: URL

    public init(url: URL) { self.url = url }

    public static let standard = PadFile(
        url: URL.applicationSupportDirectory.appending(path: "Rim/pads.json"))

    public func load() -> PadLibrary {
        guard let data = try? Data(contentsOf: url) else { return .standard }
        if var library = try? JSONDecoder().decode(PadLibrary.self, from: data) {
            library.updateUntouchedPads()
            return library
        }
        let aside = url.deletingLastPathComponent().appending(path: "pads-unreadable-\(Int(Date().timeIntervalSince1970)).json")
        try? FileManager.default.moveItem(at: url, to: aside)
        return .standard
    }

    public func save(_ library: PadLibrary) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        try encoder.encode(library).write(to: url, options: .atomic)
    }
}
