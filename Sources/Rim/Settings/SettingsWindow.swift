import AppKit
import SwiftUI

/// Rim lives in the menu bar and joins the Dock only while this window is open.
@MainActor
final class SettingsWindow: NSObject, NSWindowDelegate {
    private let controller: Controller
    private var window: NSWindow?

    init(controller: Controller) { self.controller = controller }

    /// In the background it opens behind everything and leaves the user's app in front, for screenshots.
    func show(_ start: SettingsView.Start = .init(), inBackground: Bool = false, isMenu: Bool = false) {
        if window != nil { NotificationCenter.default.post(name: .showPage, object: start.page) }
        if window == nil {
            let window = NSWindow(
                contentRect: CGRect(x: 0, y: 0, width: 900, height: 750),
                styleMask: [.titled, .closable, .miniaturizable, .resizable, .fullSizeContentView],
                backing: .buffered, defer: false)
            let root = isMenu ? AnyView(MenuPanel(controller: controller)) : AnyView(SettingsView(controller: controller, start: start))
            let host = NSHostingController(rootView: root)
            host.sizingOptions = .minSize // the window decides its size, not the content
            window.contentViewController = host
            window.title = "Rim"
            window.titleVisibility = .hidden // the pad's own name is the title
            window.titlebarAppearsTransparent = true
            window.isReleasedWhenClosed = false
            window.delegate = self
            window.setContentSize(isMenu ? host.view.fittingSize : CGSize(width: 900, height: 750))
            window.layoutIfNeeded()
            window.center()
            self.window = window
        }
        if inBackground {
            window?.orderBack(nil)
            return
        }
        NSApp.setActivationPolicy(.regular)
        window?.makeKeyAndOrderFront(nil)
        NSApp.activate()
    }

    func windowWillClose(_ notification: Notification) {
        window = nil
        NSApp.setActivationPolicy(.accessory)
    }
}
