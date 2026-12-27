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
        case done(result: Pad, before: Pad, notes: [PadProposal.Note], source: PadResearch.Source)
        case failed(String, source: PadResearch.Source)
    }

    private(set) var jobs: [Pad.ID: Job] = [:]
    @ObservationIgnored private var tasks: [Pad.ID: Task<Void, Never>] = [:]
    private let store: PadStore

    init(store: PadStore) { self.store = store }

    func start(_ pad: Pad, from source: PadResearch.Source) {
        dismiss(pad.id)
        let running = pad.apps.first { !NSRunningApplication.runningApplications(withBundleIdentifier: $0).isEmpty }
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

    func undo(_ id: Pad.ID) {
        if case .done(_, let before, _, _) = jobs[id] { store.update(id) { $0 = before } }
        dismiss(id)
    }

    private func research(_ id: Pad.ID, _ name: String, _ bundleID: String, _ source: PadResearch.Source) async -> Job {
        do {
            let app = NSRunningApplication.runningApplications(withBundleIdentifier: bundleID).first
            var menu: [Command] = []
            if let app { menu = await MenuReader.commands(of: app.processIdentifier) }
            if app == nil, source == .menus { throw PadResearch.Failure.appClosed }
            let proposal = try await PadResearch.propose(for: name, bundleID: bundleID, menu: menu, from: source)
            try Task.checkCancellation()
            guard let before = store.library[id] else { throw PadResearch.Failure.nothingFound }
            let (result, notes) = proposal.apply(to: before, menu: menu, symbol: SymbolGuess.symbol)
            guard !notes.isEmpty else { throw PadResearch.Failure.nothingFound }
            store.update(id) { $0 = result }
            return .done(result: result, before: before, notes: notes, source: source)
        } catch PadResearch.Failure.appClosed {
            return .failed("Open \(name) first, so Rim can read its menus.", source: source)
        } catch PadResearch.Failure.noMenus {
            return .failed("\(name) shows no shortcuts in its menus, so there is nothing to choose from.", source: source)
        } catch PadResearch.Failure.signedOut {
            return .failed("Claude Code isn't signed in. Run “claude auth login” in Terminal, then try again.", source: source)
        } catch PadResearch.Failure.noModel {
            return .failed("This needs Apple Intelligence, or the free app Ollama with the model \(Qwen.model).", source: source)
        } catch PadResearch.Failure.modelClosed {
            return .failed("Open Ollama first, then try again.", source: source)
        } catch PadResearch.Failure.searchLimit {
            return .failed("You've used today's free searches. Try again tomorrow.", source: source)
        } catch let error as URLError where error.code == .notConnectedToInternet {
            return .failed("You're offline. Connect to the internet, then try again.", source: source)
        } catch PadResearch.Failure.nothingFound {
            return .failed("No usable shortcuts turned up. Your pad hasn't changed.", source: source)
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
