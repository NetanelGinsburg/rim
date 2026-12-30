import AppKit
import SwiftUI

/// A see-through strip at the top of the screen. Clicks pass straight through it.
@MainActor
final class NotchPanel {
    static let size = CGSize(width: 760, height: 190)
    private let panel: NSPanel
    private let model: NotchModel

    init(model: NotchModel) {
        self.model = model
        panel = Self.overlay()
    }

    /// See-through, above everything, in every space.
    static func overlay() -> NSPanel {
        let panel = NSPanel(
            contentRect: CGRect(origin: .zero, size: size),
            styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.ignoresMouseEvents = true
        panel.hidesOnDeactivate = false
        panel.level = .screenSaver
        panel.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary, .stationary, .ignoresCycle]
        panel.appearance = NSAppearance(named: .darkAqua)
        return panel
    }

    func place() {
        // The notch if there is one, otherwise the top of the main screen.
        guard let screen = NSScreen.screens.first(where: { $0.safeAreaInsets.top > 0 }) ?? NSScreen.main
        else { return }
        let height = screen.safeAreaInsets.top
        var width = 200.0
        if let left = screen.auxiliaryTopLeftArea?.width, let right = screen.auxiliaryTopRightArea?.width {
            width = screen.frame.width - left - right
        }
        panel.contentView = NSHostingView(
            rootView: NotchView(model: model, notch: CGSize(width: width, height: height)))
        panel.setFrame(
            CGRect(
                x: screen.frame.midX - Self.size.width / 2, y: screen.frame.maxY - Self.size.height,
                width: Self.size.width, height: Self.size.height),
            display: true)
        panel.orderFrontRegardless()
    }
}
