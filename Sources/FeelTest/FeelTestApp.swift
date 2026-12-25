import AppKit
import RimCore
import SwiftUI

@main
struct FeelTestApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate
    @State private var model = FeelModel()

    var body: some Scene {
        Window("Rim feel test", id: "main") {
            FeelView(model: model)
                .onAppear { model.start() }
        }
        .windowResizability(.contentSize)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Notification) { NSApp.activate() }
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool { true }
    func applicationWillTerminate(_ notification: Notification) { Pointer.release() }
}

enum Pointer {
    static func hold() { CGAssociateMouseAndMouseCursorPosition(0) }
    static func release() { CGAssociateMouseAndMouseCursorPosition(1) }
}

@MainActor @Observable
final class FeelModel {
    static let buttons = [
        ("Previous", "backward.end"), ("Play", "playpause"), ("Next", "forward.end"),
        ("Screenshot", "camera.viewfinder"), ("Mute", "speaker.slash"),
    ]

    var feel = Feel.rising { didSet { configure() } }
    var steps = 20 { didSet { configure() } }
    private(set) var isHolding = false
    private(set) var snapshot = FeelEngine.Snapshot()
    private(set) var lastSample: Int?

    let surface = Trackpad.shared.surface
    let isSupported = Trackpad.shared.isAvailable && Haptics.shared.isAvailable
    let engine: FeelEngine
    private var monitor: Any?

    init() {
        engine = FeelEngine(layout: PadLayout(surface: Trackpad.shared.surface, buttonCount: Self.buttons.count)) {
            switch $0 {
            case .tick(let waveform): Haptics.shared.tick(waveform)
            case .bump: Haptics.shared.bump()
            }
        }
        if CommandLine.arguments.contains("--demo") {
            isHolding = true
            engine.setActive(true)
            _ = engine.receive([Touch(id: 1, x: 0.95, y: 0.35)])
            snapshot = engine.receive([Touch(id: 1, x: 0.95, y: 0.52)])
        }
    }

    func start() {
        guard monitor == nil else { return }
        configure()
        if !CommandLine.arguments.contains("--demo") {
            let engine = engine
            Trackpad.shared.start { [weak self] touches in
                let snapshot = engine.receive(touches)
                DispatchQueue.main.async { self?.show(snapshot) }
            }
        }
        let mask: NSEvent.EventTypeMask = [
            .flagsChanged, .keyDown, .leftMouseDown, .leftMouseUp, .leftMouseDragged, .scrollWheel,
        ]
        monitor = NSEvent.addLocalMonitorForEvents(matching: mask) { [weak self] event in
            MainActor.assumeIsolated { self?.handle(event) == true } ? nil : event
        }
        NotificationCenter.default.addObserver(
            forName: NSApplication.didResignActiveNotification, object: nil, queue: .main
        ) { [weak self] _ in
            MainActor.assumeIsolated { self?.hold(false) }
        }
    }

    private func show(_ new: FeelEngine.Snapshot) {
        if new != snapshot { snapshot = new }
    }

    private func configure() { engine.configure(feel: feel, steps: steps) }

    /// Returns true when the event is used up here.
    private func handle(_ event: NSEvent) -> Bool {
        switch event.type {
        case .flagsChanged:
            // Bit for the right ⌘ key alone (NX_DEVICERCMDKEYMASK).
            hold(event.modifierFlags.rawValue & 0x10 != 0)
            return false
        case .keyDown:
            guard let digit = event.charactersIgnoringModifiers.flatMap(Int.init),
                  Waveform.allCases.indices.contains(digit - 1) else { return false }
            if !event.isARepeat {
                Haptics.shared.tick(Waveform.allCases[digit - 1])
                lastSample = digit
            }
            return true
        default:
            return isHolding
        }
    }

    private func hold(_ value: Bool) {
        guard value != isHolding else { return }
        isHolding = value
        value ? Pointer.hold() : Pointer.release()
        snapshot = engine.setActive(value)
    }
}
