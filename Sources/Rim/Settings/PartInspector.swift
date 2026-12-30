import RimCore
import SwiftUI

/// What the selected button or edge does.
struct PartInspector: View {
    let store: PadStore
    let pad: Pad
    @Binding var part: PadPart
    let onAddButton: () -> Void

    var body: some View {
        Form {
            switch part {
            case .button(let index):
                if pad.buttons.indices.contains(index) { button(index) } else { empty }
            case .left: edge(\.left, name: "Left edge", back: "Slide down", forward: "Slide up")
            case .right: edge(\.right, name: "Right edge", back: "Slide down", forward: "Slide up")
            case .bottom: edge(\.bottom, name: "Bottom edge", back: "Slide left", forward: "Slide right")
            }
        }
        .formStyle(.grouped)
    }

    // MARK: Buttons

    private func button(_ index: Int) -> some View {
        Section {
            LabeledContent("Does") {
                ActionChooser(command: pad.buttons[index], apps: pad.apps) { new in
                    store.update(pad.id) { $0.buttons[index] = new }
                }
            }
            LabeledContent("Name and icon") {
                CommandLooks(command: binding(index)).id(index)
            }
        } header: {
            HStack {
                Text("Top button \(index + 1) of \(pad.buttons.count)")
                Spacer()
                Button("Move left", systemImage: "arrow.left") { move(index, by: -1) }.disabled(index == 0)
                Button("Move right", systemImage: "arrow.right") { move(index, by: 1) }
                    .disabled(index == pad.buttons.count - 1)
                Button("Remove button", systemImage: "trash") { remove(index) }
                Button("Add button", systemImage: "plus", action: onAddButton)
                    .disabled(pad.buttons.count == Pad.maxButtons)
                    .help(pad.buttons.count == Pad.maxButtons ? "The top edge has room for four buttons" : "Add button")
            }
            .labelStyle(.iconOnly)
            .buttonStyle(.borderless).tint(.secondary)
        }
    }

    private var empty: some View {
        Section {
            LabeledContent("The top edge has no buttons") { Button("Add a button", action: onAddButton) }
        }
    }

    private func binding(_ index: Int) -> Binding<Command> {
        Binding {
            pad.buttons.indices.contains(index) ? pad.buttons[index] : Command("", "command", .screenshotAndPaste)
        } set: { new in
            store.update(pad.id) { if $0.buttons.indices.contains(index) { $0.buttons[index] = new } }
        }
    }

    private func move(_ index: Int, by offset: Int) {
        store.update(pad.id) { $0.buttons.swapAt(index, index + offset) }
        part = .button(index + offset)
    }

    private func remove(_ index: Int) {
        store.update(pad.id) { $0.buttons.remove(at: index) }
        part = .button(max(0, index - 1))
    }

    // MARK: Edges

    private func edge(
        _ path: WritableKeyPath<Pad, EdgeControl>, name: String, back: String, forward: String
    ) -> some View {
        let control = pad[keyPath: path]
        return Section(name) {
            LabeledContent("Sliding does") {
                Menu(control.title) {
                    ForEach(EdgeControl.choices, id: \.self) { choice in
                        Button(choice.title) { store.update(pad.id) { $0[keyPath: path] = choice } }
                    }
                    Divider()
                    Button("Nothing") { store.update(pad.id) { $0[keyPath: path] = .off } }
                }
                .fixedSize()
            }
            if case .steps(let steps) = control {
                LabeledContent(forward) {
                    ActionChooser(command: steps.forward, apps: pad.apps) { new in change(path) { $0.forward = new } }
                }
                LabeledContent(back) {
                    ActionChooser(command: steps.back, apps: pad.apps) { new in change(path) { $0.back = new } }
                }
                LabeledContent("Finger movement per step") {
                    HStack {
                        Slider(
                            value: Binding { steps.spacing } set: { new in
                                change(path, isCustom: false) { $0.spacing = (new * 2).rounded() / 2 }
                            },
                            in: StepControl.spacingRange)
                            .frame(width: 180)
                        Text("\(steps.spacing.formatted()) mm").monospacedDigit().frame(width: 56, alignment: .trailing)
                    }
                }
            }
        }
    }

    private func change(
        _ path: WritableKeyPath<Pad, EdgeControl>, isCustom: Bool = true, _ edit: (inout StepControl) -> Void
    ) {
        store.update(pad.id) {
            guard case .steps(var steps) = $0[keyPath: path] else { return }
            edit(&steps)
            if isCustom { steps.title = "\(steps.back.title) / \(steps.forward.title)" }
            $0[keyPath: path] = .steps(steps)
        }
    }
}

private struct CommandLooks: View {
    @Binding var command: Command
    @State private var isPicking = false

    var body: some View {
        HStack {
            TextField("Name", text: $command.title, prompt: Text("Name"))
                .labelsHidden()
                .textFieldStyle(.roundedBorder)
                .multilineTextAlignment(.leading)
                .frame(width: 170)
            Button { isPicking = true } label: { Image(systemName: command.symbol).frame(width: 20, height: 16) }
                .accessibilityLabel("Change icon")
                .popover(isPresented: $isPicking) {
                    ScrollView {
                        LazyVGrid(columns: Array(repeating: GridItem(.fixed(34), spacing: 4), count: 8), spacing: 4) {
                            ForEach(SymbolGuess.gallery, id: \.self) { symbol in
                                Button {
                                    command.symbol = symbol
                                    isPicking = false
                                } label: {
                                    Image(systemName: symbol)
                                        .font(.system(size: 15))
                                        .frame(width: 34, height: 30)
                                        .background(.primary.opacity(symbol == command.symbol ? 0.12 : 0), in: .rect(cornerRadius: 5))
                                        .contentShape(.rect)
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(12)
                    }
                    .frame(height: 250)
                }
        }
    }
}
