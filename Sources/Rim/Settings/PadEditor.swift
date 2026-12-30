import RimCore
import SwiftUI

struct PadEditor: View {
    let controller: Controller
    let pad: Pad
    @Binding var part: PadPart
    @Binding var page: SettingsView.Page
    @State private var isAddingApp = false
    @State private var isConfirmingRemoval = false
    @State private var isChoosingSource = false
    @State private var isChoosingControls = false

    private var store: PadStore { controller.store }
    private var isEveryday: Bool { pad.id == store.library.everyday.id }
    private var original: Pad? { PadLibrary.standard[pad.id] }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header.padding(.horizontal, 24).padding(.top, 4)
            ResearchBar(researcher: controller.researcher, pad: pad) { isChoosingControls = true }
                .padding(.horizontal, 24).padding(.top, 12)
            TrackpadDrawing(controller: controller, pad: pad, part: $part, onAddButton: addButton)
                .aiRim(isAIWorking, cornerRadius: 14)
                .frame(maxWidth: 640)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding(.horizontal, 24)
                .padding(.vertical, 18)
            Divider()
            PartInspector(store: store, pad: pad, part: $part, onAddButton: addButton)
                .id(pad.id)
                .frame(height: 250)
            hint
        }
        .onChange(of: options != nil) { _, isFound in isChoosingControls = isFound }
        .sheet(isPresented: $isChoosingControls) {
            if let options {
                OptionsSheet(app: pad.name, options: options) { change in
                    isChoosingControls = false
                    if let change { controller.researcher.apply(pad.id, change) }
                }
            }
        }
        .onChange(of: controller.live) { _, live in selectTouched(live) }
        .confirmationDialog("Remove the \(pad.name) pad?", isPresented: $isConfirmingRemoval) {
            Button("Remove", role: .destructive) {
                let id = pad.id
                controller.researcher.dismiss(id)
                page = .pad(store.library.everyday.id)
                store.update { $0.pads.removeAll { $0.id == id } }
            }
        } message: {
            Text("\(pad.name) will use the everyday pad instead.")
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            ForEach(pad.apps.prefix(3), id: \.self) { AppIcon(bundleID: $0, size: 34) }
            VStack(alignment: .leading, spacing: 2) {
                Text(pad.name).font(.title2.weight(.semibold))
                Text(subtitle).foregroundStyle(.secondary)
            }
            Spacer()
            if !isEveryday {
                Button("Find best controls…") { isChoosingSource = true }
                    .disabled(isResearching)
                    .popover(isPresented: $isChoosingSource, arrowEdge: .bottom) {
                        ResearchChooser(app: InstalledApp.name(pad.apps.first ?? "")) { source in
                            isChoosingSource = false
                            controller.researcher.start(pad, from: source)
                        } onConnect: {
                            isChoosingSource = false
                            page = .settings
                        }
                    }
            }
            Menu("Edit pad") {
                if !isEveryday {
                    Button("Also use for another app…") { isAddingApp = true }
                    if pad.apps.count > 1 {
                        Menu("Stop using for") {
                            ForEach(pad.apps, id: \.self) { app in
                                Button(InstalledApp.name(app)) { store.update(pad.id) { $0.apps.removeAll { $0 == app } } }
                            }
                        }
                    }
                }
                if let original, original != pad {
                    Button("Reset to original") { store.update(pad.id) { $0 = original } }
                }
                if !isEveryday {
                    Divider()
                    Button("Remove pad…", role: .destructive) { isConfirmingRemoval = true }
                }
            }
            .fixedSize()
            .disabled(isEveryday && original == pad)
            .popover(isPresented: $isAddingApp) {
                AppPicker(exclude: Set(pad.apps)) { bundleID in
                    isAddingApp = false
                    store.update { $0.move(app: bundleID, to: pad.id) }
                }
            }
        }
    }

    private var options: ControlOptions? {
        if case .found(let options) = controller.researcher.jobs[pad.id] { options } else { nil }
    }

    private var isResearching: Bool {
        if case .working = controller.researcher.jobs[pad.id] { true } else { false }
    }

    private var isAIWorking: Bool {
        if case .working(let source) = controller.researcher.jobs[pad.id] { source.usesAI } else { false }
    }

    private var subtitle: String {
        isEveryday
            ? "Used in every app that has no pad of its own"
            : "Used in " + pad.apps.map(InstalledApp.name).formatted(.list(type: .and))
    }

    private var hint: some View {
        Text("Hold \(controller.preferences.holdKey.name) and touch an edge to select it. While this window is in front, nothing is pressed.")
            .font(.callout)
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity)
            .padding(.bottom, 14)
    }

    private func selectTouched(_ live: PadEngine.Snapshot) {
        guard controller.isPractising, live.pad.id == pad.id else { return }
        switch live.zone {
        case .left: part = .left
        case .right: part = .right
        case .bottom: part = .bottom
        case .top: if let button = live.button { part = .button(button) }
        case .middle, nil: break
        }
    }

    private func addButton() {
        guard pad.buttons.count < Pad.maxButtons else { return }
        let new = Command.everywhere.first { !pad.buttons.contains($0) } ?? Command.everywhere[0]
        store.update(pad.id) { $0.buttons.append(new) }
        part = .button(pad.buttons.count)
    }
}
