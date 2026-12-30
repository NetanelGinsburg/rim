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

/// Runs the search for an app's best controls. It goes on when the user looks at another pad.
@MainActor @Observable
final class PadResearcher {
    enum Job {
        case working(PadResearch.Source)
        /// Waiting for the user to choose.
        case found(ControlOptions)
        case applied(Pad, before: Pad)
        case failed(String, source: PadResearch.Source)
    }

    private(set) var jobs: [Pad.ID: Job] = [:]
    @ObservationIgnored private var tasks: [Pad.ID: Task<Void, Never>] = [:]
    private let store: PadStore

    init(store: PadStore) { self.store = store }

    /// - Parameter app: which of the pad's apps to look at. Without one it's an app that is open.
    func start(_ pad: Pad, app: String? = nil, from source: PadResearch.Source) {
        dismiss(pad.id)
        let running = app ?? pad.apps.first { !NSRunningApplication.runningApplications(withBundleIdentifier: $0).isEmpty }
        guard let bundleID = running ?? pad.apps.first else { return }
        let name = InstalledApp.name(bundleID)
        jobs[pad.id] = .working(source)
        tasks[pad.id] = Task {
            let job = await research(pad.id, name, bundleID, source)
            guard !Task.isCancelled else { return }
            jobs[pad.id] = job
        }
    }

    /// Also stops a search that is still running.
    func dismiss(_ id: Pad.ID) {
        tasks.removeValue(forKey: id)?.cancel()
        jobs[id] = nil
    }

    func apply(_ id: Pad.ID, _ change: (inout Pad) -> Void) {
        guard let before = store.library[id] else { return }
        store.update(id, change)
        guard let after = store.library[id], after != before else { return dismiss(id) }
        jobs[id] = .applied(after, before: before)
    }

    /// An AI agent has changed this pad. The user can undo it like any other change.
    func noteChange(_ id: Pad.ID, before: Pad) {
        dismiss(id)
        if let after = store.library[id], after != before { jobs[id] = .applied(after, before: before) }
    }

    func undo(_ id: Pad.ID) {
        if case .applied(_, let before) = jobs[id] {
            // The pad keeps its own name and apps, also when it was new.
            store.update(id) { ($0.left, $0.right, $0.bottom, $0.buttons) = (before.left, before.right, before.bottom, before.buttons) }
        }
        dismiss(id)
    }

    private func research(_ id: Pad.ID, _ name: String, _ bundleID: String, _ source: PadResearch.Source) async -> Job {
        do {
            let app = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).first
            var menu: [Command] = []
            if let app { menu = await MenuReader.commands(of: app.processIdentifier) }
            if app == nil, source == .menus { throw PadResearch.Failure.appClosed }
            guard let pad = store.library[id] else { throw PadResearch.Failure.nothingFound }
            return .found(try await PadResearch.options(for: name, bundleID: bundleID, pad: pad, menu: menu, from: source))
        } catch PadResearch.Failure.appClosed {
            return .failed("Open \(name) first, so Rim can read its menus.", source: source)
        } catch PadResearch.Failure.signedOut {
            return .failed("Claude Code isn't signed in. Use Search with AI instead, or sign in to Claude Code first.", source: source)
        } catch PadResearch.Failure.searchLimit {
            return .failed("You've used today's free searches. Try again tomorrow.", source: source)
        } catch let error as URLError where error.code == .notConnectedToInternet {
            return .failed("You're offline. Connect to the internet, then try again.", source: source)
        } catch PadResearch.Failure.nothingFound {
            return .failed("No new shortcuts turned up for \(name). Your pad hasn't changed.", source: source)
        } catch {
            return .failed("That didn't work. Your pad hasn't changed.", source: source)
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

    /// What the app's maker calls it. Only there are consoles and inspectors everyday tools.
    static func isForDevelopers(_ bundleID: String) -> Bool {
        url(bundleID).flatMap(Bundle.init(url:))?.infoDictionary?["LSApplicationCategoryType"] as? String == "public.app-category.developer-tools"
    }

    /// Where links open.
    static var defaultBrowser: String? {
        NSWorkspace.shared.urlForApplication(toOpen: URL(string: "https://example.com")!).flatMap { Bundle(url: $0)?.bundleIdentifier }
    }

    /// AI apps on this Mac, the best known first. Found by name, because some of them have changed their identifier.
    static func ai() -> [String] {
        let names = ["Claude", "ChatGPT", "Grok", "Codex", "Gemini", "Grok Build", "Perplexity", "Copilot", "Cursor", "Windsurf", "LM Studio", "Goose"]
        return names.compactMap { name in
            ["/Applications", NSHomeDirectory() + "/Applications"].lazy.compactMap { Bundle(path: "\($0)/\(name).app")?.bundleIdentifier }.first
        }
    }

    static func icon(_ bundleID: String) -> NSImage? {
        url(bundleID).map { NSWorkspace.shared.icon(forFile: $0.path) }
    }

    /// Everything in the Applications folders, and the Finder, by name.
    static func all() -> [String] {
        let folders = ["/Applications", "/System/Applications", "/Applications/Utilities", NSHomeDirectory() + "/Applications"]
        let found = folders.flatMap { folder in
            ((try? FileManager.default.contentsOfDirectory(atPath: folder)) ?? [])
                .filter { $0.hasSuffix(".app") }
                .compactMap { Bundle(path: folder + "/" + $0)?.bundleIdentifier }
        }
        return Set(found + ["com.apple.finder"]).subtracting([Bundle.main.bundleIdentifier ?? ""])
            .map { ($0, name($0)) }
            .sorted { $0.1.localizedStandardCompare($1.1) == .orderedAscending }
            .map(\.0)
    }
}
