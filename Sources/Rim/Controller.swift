import AppKit
import RimCore

/// Connects the trackpad, the key, the actions and the notch.
@MainActor @Observable
final class Controller {
    enum Status { case ready, needsPermission, noTrackpad }

    private(set) var status = Status.needsPermission
    var isPaused = false { didSet { if isPaused { hold(false) } } }

    let store: PadStore
    let researcher: PadResearcher
    let preferences: Preferences
    /// What the finger is doing, for the window and the menu.
    private(set) var live: PadEngine.Snapshot
    private(set) var fingers: [Touch] = []
    /// The pad open in Rim's window. It is the one being tried there.
    var editedPad: Pad.ID = "everyday" { didSet { refreshPad() } }
    /// How many views are drawing fingers; nobody watching means nothing to update.
    @ObservationIgnored var watchers = 0
    private let engine: PadEngine
    private let notch = NotchModel()
    private let switcher = AppSwitcher()
    private let runner = ActionRunner()
    @ObservationIgnored private var panel: NotchPanel?
    @ObservationIgnored private var tap: InputTap?
    @ObservationIgnored private var last: PadEngine.Snapshot?
    @ObservationIgnored private var frontApp: String?
    @ObservationIgnored private lazy var settings = SettingsWindow(controller: self)

    init() {
        let isDemo = CommandLine.arguments.contains { $0 == "--demo" || $0 == "--settings" }
        store = PadStore(file: isDemo ? nil : .standard)
        researcher = PadResearcher(store: store)
        preferences = Preferences(defaults: isDemo ? nil : .standard)
        let relay = OutputRelay()
        engine = PadEngine(surface: Trackpad.shared.surface, pad: store.library.everyday) { relay.send($0) }
        live = engine.snapshot
        preferences.onChange = { [weak self] in self?.applyPreferences() }
        store.onChange = { [weak self] _ in self?.refreshPad() }
        relay.handler = { [weak self] output in
            DispatchQueue.main.async { MainActor.assumeIsolated { self?.perform(output) } }
        }
    }

    func start() {
        let panel = NotchPanel(model: notch)
        panel.place()
        self.panel = panel
        observeApps()
        applyPreferences()
        if showDemo() || showSettingsDemo() { return }
        // Once, so the first launch shows something. Later launches stay quiet in the menu bar.
        if !UserDefaults.standard.bool(forKey: "hasOpened") {
            UserDefaults.standard.set(true, forKey: "hasOpened")
            open(.guide)
        }

        guard Trackpad.shared.isAvailable, Haptics.shared.isAvailable else {
            status = .noTrackpad
            return
        }
        let engine = engine
        tap = InputTap(holdKey: preferences.holdKey, ownsFinger: { engine.ownsFinger }, onHold: { [weak self] in self?.hold($0) })
        if !AXIsProcessTrusted() { askForPermission() }
        Task { await waitForPermission() }
    }

    private func waitForPermission() async {
        while !(AXIsProcessTrusted() && tap?.start() == true) { try? await Task.sleep(for: .seconds(1)) }
        status = .ready
        let engine = engine
        Trackpad.shared.start { [weak self] touches in
            let snapshot = engine.receive(touches)
            DispatchQueue.main.async { MainActor.assumeIsolated { self?.show(snapshot, touches) } }
        }
    }

    func stop() { tap?.releasePointer() }

    func askForPermission() {
        // The value of kAXTrustedCheckOptionPrompt, which Swift 6 will not let us read.
        _ = AXIsProcessTrustedWithOptions(["AXTrustedCheckOptionPrompt": true] as CFDictionary)
    }

    private func hold(_ held: Bool) {
        guard held != engine.snapshot.isHeld, !(held && isPaused) else { return }
        let snapshot = engine.setHeld(held)
        show(snapshot)
        if !held { notch.keyReleased() }
    }

    private func applyPreferences() {
        Haptics.shared.use(preferences.haptics)
        engine.setEdge(preferences.edge)
        if tap?.holdKey != preferences.holdKey {
            hold(false)
            tap?.holdKey = preferences.holdKey
        }
        notch.isEnabled = preferences.showsNotch
    }

    /// In Rim's own window every touch is practice: it ticks and shows, but presses nothing.
    var isPractising: Bool { frontApp == Bundle.main.bundleIdentifier }

    private func show(_ snapshot: PadEngine.Snapshot, _ touches: [Touch] = []) {
        if watchers > 0 {
            let shown = snapshot.isHeld ? touches : []
            if shown != fingers { fingers = shown }
        }
        guard snapshot != last else { return }
        last = snapshot
        live = snapshot
        tap?.ownershipChanged()
        notch.update(snapshot, switcher: switcher)
    }

    private func perform(_ output: PadEngine.Output) {
        switch output {
        case .run(let action): if !isPractising { runner.run(action) }
        case .appStep(let amount): switcher.step(amount)
        case .chooseApp: if !isPractising { switcher.choose() }
        case .cancelApp, .tick, .bump: break
        }
    }

    private func observeApps() {
        if let front = NSWorkspace.shared.frontmostApplication { activated(front) }
        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification, object: nil, queue: .main
        ) { [weak self] note in
            let app = note.userInfo?[NSWorkspace.applicationUserInfoKey] as? NSRunningApplication
            MainActor.assumeIsolated { if let app { self?.activated(app) } }
        }
        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.panel?.place() }
        }
    }

    private func activated(_ app: NSRunningApplication) {
        switcher.noteActivation(of: app)
        frontApp = app.bundleIdentifier
        refreshPad()
    }

    private func refreshPad() {
        let edited = isPractising ? store.library[editedPad] : nil
        show(engine.use(edited ?? store.library.pad(for: frontApp)))
    }

    func open(_ page: SettingsView.Page) { settings.show(.init(page: page)) }

    /// `--settings [pad id|guide|settings|menu] [left|right|bottom|0-3] [--light]` opens the window without saving anything, for screenshots.
    private func showSettingsDemo() -> Bool {
        let arguments = CommandLine.arguments
        guard let flag = arguments.firstIndex(of: "--settings") else { return false }
        var start = SettingsView.Start()
        if arguments.count > flag + 1 { start.page = ["guide": .guide, "settings": .settings][arguments[flag + 1]] ?? .pad(arguments[flag + 1]) }
        if arguments.count > flag + 2 {
            start.part = switch arguments[flag + 2] {
            case "left": .left
            case "right": .right
            case "bottom": .bottom
            default: .button(Int(arguments[flag + 2]) ?? 0)
            }
        }
        if arguments.contains("--light") { NSApp.appearance = NSAppearance(named: .aqua) }
        status = .ready
        settings.show(start, inBackground: true, isMenu: arguments.contains("menu"))
        return true
    }

    /// `--demo buttons|touched|steps|apps [bundle id]` holds one display still for a screenshot.
    private func showDemo() -> Bool {
        let arguments = CommandLine.arguments
        guard let flag = arguments.firstIndex(of: "--demo"), arguments.count > flag + 1 else { return false }
        let pad = store.library.pad(for: arguments.count > flag + 2 ? arguments[flag + 2] : nil)
        switcher.step(0)
        switcher.step(2)
        let display: NotchModel.Display = switch arguments[flag + 1] {
        case "touched": .buttons(touched: 1, ran: nil)
        case "apps": .apps(selection: switcher.selection)
        case "steps":
            if case .steps(let control) = pad.bottom { .steps(control, count: 3, isForward: true) }
            else if case .steps(let control) = pad.left { .steps(control, count: -4, isForward: false) }
            else { .buttons(touched: nil, ran: nil) }
        default: .buttons(touched: nil, ran: nil)
        }
        notch.present(display, pad: pad, switcher: switcher)
        return true
    }
}

/// Vibrates at once on the trackpad's thread and passes everything else to the main thread.
private final class OutputRelay: @unchecked Sendable {
    var handler: (@Sendable (PadEngine.Output) -> Void)? // set once, before the trackpad starts

    func send(_ output: PadEngine.Output) {
        switch output {
        case .tick(let waveform): Haptics.shared.tick(waveform)
        case .bump: Haptics.shared.bump()
        default: handler?(output)
        }
    }
}
