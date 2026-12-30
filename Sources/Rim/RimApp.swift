import AppKit
import RimCore
import SwiftUI

@main
enum Main {
    static func main() {
        // An AI agent starts Rim this way. It must not become a second app.
        if CommandLine.arguments.contains("--mcp") { AgentRelay.run() } else { RimApp.main() }
    }
}

struct RimApp: App {
    @NSApplicationDelegateAdaptor private var delegate: AppDelegate

    var body: some Scene {
        MenuBarExtra {
            MenuPanel(controller: delegate.controller)
        } label: {
            Image(nsImage: MenuBarIcon.image).accessibilityLabel("Rim")
        }
        .menuBarExtraStyle(.window)
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let controller = Controller()
    func applicationDidFinishLaunching(_ notification: Notification) { controller.start() }
    /// Opening Rim again from the Applications folder or the Dock shows its window.
    func applicationShouldHandleReopen(_ sender: NSApplication, hasVisibleWindows: Bool) -> Bool {
        controller.open(.pad("everyday"))
        return false
    }
    func applicationWillTerminate(_ notification: Notification) { controller.stop() }
}
