import RimCore
import SwiftUI

/// What opens from the menu bar: the pad for the app in front, live, and the switches used most.
struct MenuPanel: View {
    let controller: Controller
    @Environment(\.dismiss) private var dismiss
    @Environment(\.openURL) private var openURL

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            if let version = controller.updates.available {
                HStack {
                    Text("Rim \(version.description) is out").font(.headline)
                    Spacer()
                    Button("Get it") {
                        dismiss()
                        openURL(AboutRim.website)
                    }
                    .buttonStyle(.borderedProminent)
                }
                Divider()
            }
            HStack {
                Text(controller.live.pad.name).font(.headline)
                Spacer()
                Text(status).foregroundStyle(.secondary)
            }
            TrackpadDrawing(controller: controller, pad: controller.live.pad, isCompact: true)
                .font(.callout)
                .frame(width: 298, height: 298 * Trackpad.shared.surface.height / Trackpad.shared.surface.width)
            if controller.status == .needsPermission {
                Button("Allow Rim in System Settings…") { controller.askForPermission() }
            }
            HapticsPicker(preferences: controller.preferences)
            Toggle(isOn: Bindable(controller).isPaused) {
                SettingLabel("Pause Rim", "Leaves the trackpad completely normal").frame(maxWidth: .infinity, alignment: .leading)
            }
            .toggleStyle(.switch)
            .controlSize(.small)
            Divider()
            Button {
                dismiss()
                openURL(AboutRim.support)
            } label: {
                Label("Support me", systemImage: "heart.fill").frame(maxWidth: .infinity)
            }
            .controlSize(.large)
            HStack {
                Button("Customize…") { open(.pad(controller.live.pad.id)) }.keyboardShortcut(",")
                Button("How to use") { open(.guide) }
                Spacer()
                Button("Quit") { NSApp.terminate(nil) }.keyboardShortcut("q")
            }
        }
        .padding(16)
        .frame(width: 330)
        .tint(.rim)
    }

    private var status: String {
        switch controller.status {
        case .ready: controller.isPaused ? "Paused" : controller.isLeftAlone ? "Off in this app" : "Hold \(controller.preferences.holdKey.name)"
        case .needsPermission: "Needs permission"
        case .noTrackpad: "No trackpad found"
        }
    }

    private func open(_ page: SettingsView.Page) {
        dismiss()
        controller.open(page)
    }
}

/// The logo in one colour: a trackpad with a finger on its rim.
enum MenuBarIcon {
    static let image: NSImage = {
        let image = NSImage(size: CGSize(width: 20, height: 16), flipped: false) { _ in
            let pad = NSBezierPath(roundedRect: CGRect(x: 1.5, y: 2, width: 16, height: 11), xRadius: 3, yRadius: 3)
            pad.lineWidth = 1.5
            NSColor.black.setStroke()
            pad.stroke()
            let finger = CGRect(x: 9, y: 9.7, width: 6.6, height: 6.6)
            NSGraphicsContext.current?.compositingOperation = .clear
            NSBezierPath(ovalIn: finger.insetBy(dx: -1.2, dy: -1.2)).fill()
            NSGraphicsContext.current?.compositingOperation = .sourceOver
            NSColor.black.setFill()
            NSBezierPath(ovalIn: finger).fill()
            return true
        }
        image.isTemplate = true
        return image
    }()
}
