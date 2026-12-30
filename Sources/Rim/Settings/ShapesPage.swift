import RimCore
import SwiftUI

/// The shapes that run something when they are drawn in the middle of the trackpad.
struct ShapesPage: View {
    let controller: Controller
    @State private var isAdding = false
    @State private var removing: DrawnShape?

    private var store: PadStore { controller.store }
    private var missing: [DrawnShape] {
        DrawnShape.standard.filter { shape in !store.library.shapes.contains { $0.id == shape.id } }
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("Shapes").font(.title2.weight(.semibold))
                    Text("Draw them in the middle of the trackpad, in one line. They work in every app.")
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 16)
                Button("Add shape…") { isAdding = true }.buttonStyle(.borderedProminent)
            }
            .padding(.horizontal, 24)
            .padding(.top, 4)
            if controller.preferences.drawsShapes, !store.library.shapes.isEmpty {
                PracticeBanner(text: "Hold \(controller.preferences.holdKey.name) and draw a shape. While this window is in front, Rim only shows which one it recognized.")
                    .padding(.horizontal, 20)
                    .padding(.top, 16)
            }
            Form {
                if !controller.preferences.drawsShapes {
                    Section {
                        Toggle(isOn: Bindable(controller.preferences).drawsShapes) { SettingLabel("Draw shapes", "This is off, so the shapes below do nothing") }
                    }
                }
                Section {
                    ForEach(store.library.shapes) { row($0) }
                    if store.library.shapes.isEmpty { Text("No shapes yet. Add one and draw it three times.").foregroundStyle(.secondary) }
                } footer: {
                    if !missing.isEmpty {
                        HStack {
                            Spacer()
                            Button("Bring back removed shapes") { store.update { $0.shapes += missing } }.buttonStyle(.link)
                        }
                    }
                }
            }
            .formStyle(.grouped)
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .sheet(isPresented: $isAdding) { NewShapeSheet(controller: controller) { isAdding = false } }
        .confirmationDialog(
            "Remove \(removing?.name ?? "")?", isPresented: Binding { removing != nil } set: { if !$0 { removing = nil } }, presenting: removing
        ) { shape in
            Button("Remove", role: .destructive) { store.update { $0.shapes.removeAll { $0.id == shape.id } } }
        }
    }

    private func row(_ shape: DrawnShape) -> some View {
        let isDrawn = if case .ran(let last) = controller.live.drawing { last.id == shape.id } else { false }
        return HStack(spacing: 14) {
            ShapeGlyph(shape: shape)
                .foregroundStyle(isDrawn ? AnyShapeStyle(Color.rimText) : AnyShapeStyle(.primary))
                .frame(width: 26, height: 26)
            Text(shape.name).lineLimit(1)
            if isDrawn { Text("Recognized").fontWeight(.semibold).foregroundStyle(Color.rimText) }
            Spacer(minLength: 12)
            ActionChooser(command: shape.command, apps: []) { new in change(shape.id) { $0.command = new } }
            Button("Remove \(shape.name)", systemImage: "trash") { removing = shape }
                .labelStyle(.iconOnly)
                .buttonStyle(.borderless).tint(.secondary)
            Toggle("Use \(shape.name)", isOn: Binding { shape.isOn } set: { new in change(shape.id) { $0.isOn = new } })
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.small)
        }
        .padding(.vertical, 4)
        .animation(.easeOut(duration: 0.15), value: isDrawn)
    }

    private func change(_ id: DrawnShape.ID, _ edit: (inout DrawnShape) -> Void) {
        store.update { library in
            if let index = library.shapes.firstIndex(where: { $0.id == id }) { edit(&library.shapes[index]) }
        }
    }
}

/// Draw it three times, name it, choose what it does.
struct NewShapeSheet: View {
    let controller: Controller
    let onClose: () -> Void
    @State var drawings: [[CGPoint]] = []
    @State var name = ""
    @State var command = Command.everywhere[0]
    @State private var problem: String?

    private var surface: CGSize { Trackpad.shared.surface }
    private var isTaught: Bool { drawings.count >= DrawnShape.examplesNeeded }

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                Text("New shape").font(.headline)
                Text(isTaught ? "Got it. Now name it and choose what it does."
                    : "Hold \(controller.preferences.holdKey.name) and draw it \(DrawnShape.examplesNeeded) times, in one line each time.")
                    .foregroundStyle(.secondary)
            }
            canvas
            HStack(spacing: 10) {
                ForEach(0..<DrawnShape.examplesNeeded, id: \.self) { index in
                    ZStack {
                        RoundedRectangle(cornerRadius: 6).strokeBorder(.primary.opacity(0.15))
                        if drawings.indices.contains(index) {
                            ShapeGlyph(shape: DrawnShape(name: "", drawings: [drawings[index]], command: command)).padding(9)
                        } else {
                            Text("\(index + 1)").foregroundStyle(.tertiary).monospacedDigit()
                        }
                    }
                    .frame(width: 46, height: 46)
                }
                if let problem { Text(problem).font(.callout).fixedSize(horizontal: false, vertical: true) }
                Spacer(minLength: 0)
                Button("Start over") {
                    drawings = []
                    problem = nil
                }
                .disabled(drawings.isEmpty)
            }
            Divider()
            LabeledContent("Name") {
                TextField("Name", text: $name, prompt: Text("Star")).labelsHidden().textFieldStyle(.roundedBorder).frame(width: 220)
            }
            LabeledContent("Does") { ActionChooser(command: command, apps: []) { command = $0 } }
            HStack {
                Spacer()
                Button("Cancel", role: .cancel, action: onClose).keyboardShortcut(.cancelAction)
                Button("Add shape") {
                    let title = name.trimmingCharacters(in: .whitespaces)
                    let shape = DrawnShape(name: title.isEmpty ? "My shape" : title, drawings: drawings, command: command)
                    controller.store.update { $0.shapes.append(shape) }
                    onClose()
                }
                .keyboardShortcut(.defaultAction)
                .disabled(!isTaught)
            }
        }
        .padding(20)
        .frame(width: 460)
        .onAppear { controller.onDrawn = { add($0) } }
        .onDisappear { controller.onDrawn = nil }
    }

    /// The trackpad, with the line under the finger.
    private var canvas: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 12).fill(.background)
            RoundedRectangle(cornerRadius: 12).strokeBorder(.primary.opacity(0.2))
            if !controller.live.stroke.isEmpty {
                ShapePath(points: controller.live.stroke, area: surface)
                    .stroke(Color.rim, style: .init(lineWidth: 4, lineCap: .round, lineJoin: .round))
            } else if let last = drawings.last {
                ShapePath(points: last, area: surface).stroke(.primary.opacity(0.25), style: .init(lineWidth: 4, lineCap: .round, lineJoin: .round))
            } else {
                Text("Draw on your trackpad").foregroundStyle(.tertiary)
            }
        }
        .aspectRatio(surface.width / surface.height, contentMode: .fit)
        .frame(maxHeight: 210)
        .frame(maxWidth: .infinity)
    }

    func add(_ drawing: [CGPoint]) {
        guard !isTaught else { return }
        if let same = ShapeMatcher.match(drawing, among: controller.store.library.shapes) {
            problem = "Too much like \(same.name). Draw something else."
        } else if let first = drawings.first, !ShapeMatcher.isAlike(first, drawing) {
            problem = "That looked different from the first one. Try again."
        } else {
            problem = nil
            drawings.append(drawing)
        }
    }
}
