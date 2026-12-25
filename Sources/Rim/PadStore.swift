import AppKit
import RimCore

@MainActor @Observable
final class PadStore {
    private(set) var library: PadLibrary
    private(set) var saveFailed = false
    @ObservationIgnored var onChange: (PadLibrary) -> Void = { _ in }
    private let file: PadFile?

    /// Without a file nothing is saved, for screenshots.
    init(file: PadFile?) {
        self.file = file
        library = file?.load() ?? .standard
    }

    func update(_ change: (inout PadLibrary) -> Void) {
        var new = library
        change(&new)
        guard new != library else { return }
        library = new
        do {
            try file?.save(new)
            saveFailed = false
        } catch {
            saveFailed = true
        }
        onChange(new)
    }

    func update(_ id: Pad.ID, _ change: (inout Pad) -> Void) {
        update { library in
            guard var pad = library[id] else { return }
            change(&pad)
            library[id] = pad
        }
    }
}

/// Names and icons of installed apps.
enum InstalledApp {
    static func url(_ bundleID: String) -> URL? {
        NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID)
    }

    static func name(_ bundleID: String) -> String {
        guard let url = url(bundleID) else { return bundleID }
        return FileManager.default.displayName(atPath: url.path).replacingOccurrences(of: ".app", with: "")
    }

    static func icon(_ bundleID: String) -> NSImage? {
        url(bundleID).map { NSWorkspace.shared.icon(forFile: $0.path) }
    }

    /// Everything in the Applications folders, by name.
    static func all() -> [String] {
        let folders = ["/Applications", "/System/Applications", "/Applications/Utilities", NSHomeDirectory() + "/Applications"]
        let found = folders.flatMap { folder in
            ((try? FileManager.default.contentsOfDirectory(atPath: folder)) ?? [])
                .filter { $0.hasSuffix(".app") }
                .compactMap { Bundle(path: folder + "/" + $0)?.bundleIdentifier }
        }
        return Set(found).subtracting([Bundle.main.bundleIdentifier ?? ""])
            .map { ($0, name($0)) }
            .sorted { $0.1.localizedStandardCompare($1.1) == .orderedAscending }
            .map(\.0)
    }
}
