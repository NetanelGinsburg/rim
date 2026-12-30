import RimCore
import SwiftUI

/// The user picks up to four buttons and a slide for each edge.
struct OptionsSheet: View {
    let app: String
    let options: ControlOptions
    let onDone: (_ change: ((inout Pad) -> Void)?) -> Void
    /// In the order they were ticked, which is their order on the trackpad.
    @State private var chosen: [Action]
    @State private var left: EdgeControl
    @State private var right: EdgeControl
    @State private var bottom: EdgeControl

    init(app: String, options: ControlOptions, onDone: @escaping (_ change: ((inout Pad) -> Void)?) -> Void) {
        self.app = app
        self.options = options
        self.onDone = onDone
        _chosen = State(initialValue: options.buttons.prefix(Pad.maxButtons).map(\.id))
        _left = State(initialValue: options.left)
        _right = State(initialValue: options.right)
        _bottom = State(initialValue: options.bottom)
    }

    private var isFull: Bool { chosen.count >= Pad.maxButtons }

    var body: some View {
        VStack(spacing: 0) {
            Text("Choose controls for \(app)")
                .font(.headline)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, 20)
                .padding(.top, 18)
            Form {
                Section {
                    ForEach(options.buttons) { row($0) }
                } header: {
                    HStack {
                        Text("Top buttons")
                        Spacer()
                        Text(isFull ? "4 of 4. Untick one to swap it." : "\(chosen.count) of \(Pad.maxButtons)")
                            .foregroundStyle(.secondary)
                            .monospacedDigit()
                    }
                }
                Section("Slides") {
                    edge("Left edge", $left)
                    edge("Right edge", $right)
                    edge("Bottom edge", $bottom)
                }
            }
            .formStyle(.grouped)
            Divider()
            HStack {
                Spacer()
                Button("Cancel", role: .cancel) { onDone(nil) }.keyboardShortcut(.cancelAction)
                Button("Use these") {
                    let commands = chosen.compactMap { id in options.buttons.first { $0.id == id }?.command }
                    let edges = (left, right, bottom)
                    onDone { pad in
                        pad.buttons = commands
                        (pad.left, pad.right, pad.bottom) = edges
                    }
                }
                .keyboardShortcut(.defaultAction)
            }
            .padding(16)
        }
        .frame(width: 480, height: 600)
    }

    private func row(_ button: ControlOptions.Button) -> some View {
        let isOn = chosen.contains(button.id)
        return Toggle(isOn: Binding { isOn } set: { new in
            if new { if !isFull { chosen.append(button.id) } } else { chosen.removeAll { $0 == button.id } }
        }) {
            HStack(spacing: 10) {
                Image(systemName: button.command.symbol).frame(width: 20)
                VStack(alignment: .leading, spacing: 1) {
                    Text(button.command.title)
                    Text(button.why).font(.callout).foregroundStyle(.secondary)
                }
                Spacer()
                Text(button.command.action.shortcut ?? "").foregroundStyle(.secondary)
            }
        }
        .toggleStyle(.checkbox)
        .disabled(!isOn && isFull)
    }

    private func edge(_ name: String, _ choice: Binding<EdgeControl>) -> some View {
        Picker(name, selection: choice) {
            ForEach(options.slides) { slide in Text(label(slide.control)).tag(slide.control) }
            Divider()
            Text("Nothing").tag(EdgeControl.off)
        }
    }

    private func label(_ control: EdgeControl) -> String {
        guard case .steps(let steps) = control, let back = steps.back.action.shortcut, let forward = steps.forward.action.shortcut else {
            return control.title
        }
        return "\(control.title)   \(back)  \(forward)"
    }
}
