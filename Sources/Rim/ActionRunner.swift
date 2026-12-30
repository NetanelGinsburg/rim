import AppKit
import RimCore

@MainActor
final class ActionRunner {
    private let keys = DispatchQueue(label: "rim.keys", qos: .userInteractive)
    private var pasteTask: Task<Void, Never>?

    func run(_ action: Action) {
        switch action {
        case .keys(let strokes): press(strokes)
        case .screenshotAndPaste: screenshotAndPaste()
        case .windowLeft: moveWindow(toRight: false)
        case .windowRight: moveWindow(toRight: true)
        case .openApp(let bundleID): open(bundleID)
        case .type(let text): type(text)
        case .sleepDisplay: sleepDisplay()
        }
    }

    private func open(_ bundleID: String) {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID) else { return }
        NSWorkspace.shared.openApplication(at: url, configuration: NSWorkspace.OpenConfiguration())
    }

    private func type(_ text: String) {
        keys.async {
            let source = CGEventSource(stateID: .privateState)
            // One character at a time: an event holds only a few, and an emoji must not be cut in half.
            for character in text {
                let units = Array(String(character).utf16)
                for isDown in [true, false] {
                    guard let event = CGEvent(keyboardEventSource: source, virtualKey: 0, keyDown: isDown) else { return }
                    event.flags = []
                    event.keyboardSetUnicodeString(stringLength: units.count, unicodeString: units)
                    event.post(tap: .cghidEventTap)
                }
                usleep(4_000)
            }
        }
    }

    private func sleepDisplay() {
        let process = Process()
        process.executableURL = URL(filePath: "/usr/bin/pmset")
        process.arguments = ["displaysleepnow"]
        try? process.run()
    }

    private func press(_ strokes: [KeyStroke]) {
        keys.async {
            for (index, stroke) in strokes.enumerated() {
                if index > 0 { usleep(60_000) } // let the app react before the next key
                stroke.post()
            }
        }
    }

    /// ⌃⇧⌘4 copies an area. Once the picture is on the clipboard, paste it where the user was.
    private func screenshotAndPaste() {
        pasteTask?.cancel()
        let target = NSWorkspace.shared.frontmostApplication?.processIdentifier
        let before = NSPasteboard.general.changeCount
        press([KeyStroke(.four, [.command, .shift, .control])])
        pasteTask = Task { [weak self] in
            for _ in 0..<300 {
                try? await Task.sleep(for: .milliseconds(100))
                guard !Task.isCancelled else { return }
                let pasteboard = NSPasteboard.general
                guard pasteboard.changeCount != before else { continue }
                let isPicture = pasteboard.availableType(from: [.png, .tiff]) != nil
                if isPicture, NSWorkspace.shared.frontmostApplication?.processIdentifier == target {
                    self?.press([KeyStroke(.v, .command)])
                }
                return
            }
        }
    }

    private func moveWindow(toRight: Bool) {
        guard let app = NSWorkspace.shared.frontmostApplication,
              let window = AXUIElementCreateApplication(app.processIdentifier).element("AXFocusedWindow"),
              let frame = window.frame,
              let primary = NSScreen.screens.first else { return }
        // Accessibility measures from the top left of the main screen, AppKit from the bottom left.
        let flip = primary.frame.maxY
        let center = CGPoint(x: frame.midX, y: flip - frame.midY)
        let screen = NSScreen.screens.first { $0.frame.contains(center) } ?? primary
        let area = screen.visibleFrame
        let width = (area.width / 2).rounded(.down)
        let target = CGRect(
            x: toRight ? area.maxX - width : area.minX, y: flip - area.maxY, width: width, height: area.height)
        window.set(target)
    }
}

extension KeyStroke {
    fileprivate func post() {
        let source = CGEventSource(stateID: .privateState)
        for isDown in [true, false] {
            guard let event = CGEvent(keyboardEventSource: source, virtualKey: key.rawValue, keyDown: isDown)
            else { return }
            // Set exactly these: the held ⌘ must not leak into the shortcut.
            var flags: CGEventFlags = []
            if modifiers.contains(.command) { flags.insert(.maskCommand) }
            if modifiers.contains(.shift) { flags.insert(.maskShift) }
            if modifiers.contains(.option) { flags.insert(.maskAlternate) }
            if modifiers.contains(.control) { flags.insert(.maskControl) }
            if key.isArrow { flags.formUnion([.maskNumericPad, .maskSecondaryFn]) }
            if key.isFunctionKey { flags.insert(.maskSecondaryFn) }
            event.flags = flags
            if let typedText {
                let units = Array(typedText.utf16)
                event.keyboardSetUnicodeString(stringLength: units.count, unicodeString: units)
            }
            event.post(tap: .cghidEventTap)
        }
    }
}

extension AXUIElement {
    fileprivate func value(_ name: String) -> CFTypeRef? {
        var value: CFTypeRef?
        return AXUIElementCopyAttributeValue(self, name as CFString, &value) == .success ? value : nil
    }

    fileprivate func element(_ name: String) -> AXUIElement? {
        guard let value = value(name), CFGetTypeID(value) == AXUIElementGetTypeID() else { return nil }
        return (value as! AXUIElement)
    }

    fileprivate var frame: CGRect? {
        guard let position = value("AXPosition"), let size = value("AXSize"),
              CFGetTypeID(position) == AXValueGetTypeID(), CFGetTypeID(size) == AXValueGetTypeID()
        else { return nil }
        var frame = CGRect.zero
        AXValueGetValue(position as! AXValue, .cgPoint, &frame.origin)
        AXValueGetValue(size as! AXValue, .cgSize, &frame.size)
        return frame
    }

    fileprivate func set(_ frame: CGRect) {
        var origin = frame.origin, size = frame.size
        guard let position = AXValueCreate(.cgPoint, &origin), let extent = AXValueCreate(.cgSize, &size) else { return }
        AXUIElementSetAttributeValue(self, "AXPosition" as CFString, position)
        AXUIElementSetAttributeValue(self, "AXSize" as CFString, extent)
        // Apps with a minimum size may have shifted.
        AXUIElementSetAttributeValue(self, "AXPosition" as CFString, position)
    }
}
