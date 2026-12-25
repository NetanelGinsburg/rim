import AppKit

/// Open apps, most recently used first. The first one is where the user is now.
@MainActor
final class AppSwitcher {
    private static let limit = 9

    private var recent: [pid_t] = []
    private(set) var choices: [NSRunningApplication] = []
    private(set) var selection = 0

    func noteActivation(of app: NSRunningApplication) {
        recent.removeAll { $0 == app.processIdentifier }
        recent.insert(app.processIdentifier, at: 0)
    }

    func step(_ amount: Int) {
        if amount == 0 || choices.isEmpty { begin() }
        guard !choices.isEmpty else { return }
        selection = (selection + amount + choices.count) % choices.count
    }

    func choose() {
        guard choices.indices.contains(selection), let url = choices[selection].bundleURL else { return }
        // Opening it also brings back an app whose windows are all closed.
        let configuration = NSWorkspace.OpenConfiguration()
        configuration.activates = true
        NSWorkspace.shared.openApplication(at: url, configuration: configuration)
    }

    private func begin() {
        let open = NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular }
        let order = Dictionary(uniqueKeysWithValues: recent.enumerated().map { ($1, $0) })
        choices = Array(open.enumerated().sorted {
            (order[$0.element.processIdentifier] ?? 1000 + $0.offset) < (order[$1.element.processIdentifier] ?? 1000 + $1.offset)
        }.map(\.element).prefix(Self.limit))
        selection = 0
    }
}
