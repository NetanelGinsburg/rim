import RimCore
import SwiftUI

/// The part of the trackpad being edited.
enum PadPart: Hashable {
    case button(Int)
    case left, right, bottom
}

struct SettingsView: View {
    enum Page: Hashable {
        case pad(Pad.ID)
        case shapes, settings, guide
        /// The introduction. It takes the whole window.
        case welcome
    }

    struct Start {
        var page = Page.pad("everyday")
        var part: PadPart = .button(0)
    }

    let controller: Controller
    @State private var page: Page
    @State private var part: PadPart
    @State private var asksForSupport = false
    @Environment(\.openURL) private var openURL

    init(controller: Controller, start: Start) {
        self.controller = controller
        _page = State(initialValue: start.page)
        _part = State(initialValue: start.part)
    }

    private var store: PadStore { controller.store }

    var body: some View {
        Group {
            if page == .welcome {
                WelcomeView(controller: controller) { page = .pad($0) }
            } else {
                window
            }
        }
        .tint(.rim)
        .onChange(of: page, initial: true) { old, new in
            if case .pad(let id) = new { controller.editedPad = id } else { controller.editedPad = "everyday" }
            if old != new { part = .button(0) }
        }
        .onReceive(NotificationCenter.default.publisher(for: .showPage)) { note in
            if let page = note.object as? Page { self.page = page }
        }
    }

    private var window: some View {
        NavigationSplitView {
            Sidebar(store: store, page: $page)
                .navigationSplitViewColumnWidth(min: 190, ideal: 210, max: 260)
        } detail: {
            VStack(spacing: 0) {
                notices
                switch page {
                case .pad(let id):
                    PadEditor(
                        controller: controller, pad: store.library[id] ?? store.library.everyday, part: $part, page: $page)
                case .shapes: ShapesPage(controller: controller)
                case .settings: PreferencesPage(controller: controller)
                case .guide, .welcome: GuidePage(controller: controller) { page = .welcome }
                }
            }
            // Without a minimum of 0, a page's wrapping text can make the split view taller than the window, cutting off its top.
            .frame(minHeight: 0, maxHeight: .infinity, alignment: .top)
        }
        .frame(minWidth: 800, minHeight: 660)
        .onAppear {
            // Someone who has to fix a problem first isn't asked now.
            if controller.status == .ready, controller.preferences.takeSupportInvite() { asksForSupport = true }
        }
        .sheet(isPresented: $asksForSupport) {
            SupportSheet {
                controller.preferences.neverAsksForSupport = true
                asksForSupport = false
            } onClose: {
                asksForSupport = false
            }
        }
    }

    @ViewBuilder private var notices: some View {
        if controller.status == .needsPermission {
            Notice(text: "Rim needs your permission before it can press shortcuts for you.") {
                Button("Open System Settings…") { controller.askForPermission() }
            }
        } else if controller.status == .noTrackpad {
            Notice(text: "No vibrating trackpad found. You can still edit, but nothing will respond.") { EmptyView() }
        }
        if let version = controller.updates.available {
            Notice(text: "Rim \(version.description) is out.", symbol: "arrow.down.circle") {
                Button("Get it") { openURL(AboutRim.website) }
            }
        }
        if store.saveFailed {
            Notice(text: "Your last change couldn't be saved. Check that your disk has free space, then change it again.") { EmptyView() }
        }
    }
}

private struct Notice<Action: View>: View {
    let text: String
    var symbol = "exclamationmark.triangle"
    @ViewBuilder let action: Action

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Image(systemName: symbol)
                Text(text)
                Spacer()
                action
            }
            .padding(.horizontal, 24)
            .padding(.vertical, 10)
            Divider()
        }
    }
}

// MARK: - Sidebar

private struct Sidebar: View {
    let store: PadStore
    @Binding var page: SettingsView.Page
    @State private var isAdding = false

    var body: some View {
        List(selection: Binding { page } set: { if let new = $0 { page = new } }) {
            Section("Pads") {
                row("Everyday", "hand.point.up.left").tag(SettingsView.Page.pad(store.library.everyday.id))
                ForEach(store.library.pads) { pad in
                    Label {
                        Text(pad.name).lineLimit(1)
                    } icon: {
                        AppIcon(bundleID: pad.apps.first ?? "", size: 20)
                    }
                    .tag(SettingsView.Page.pad(pad.id))
                }
                Button { isAdding = true } label: { row("Add app…", "plus") }
                    .buttonStyle(.plain)
                    .popover(isPresented: $isAdding, arrowEdge: .trailing) {
                        AppPicker(exclude: Set(store.library.pads.flatMap(\.apps))) { bundleID in
                            isAdding = false
                            var id = store.library.everyday.id
                            store.update { id = $0.addPad(for: bundleID, name: InstalledApp.name(bundleID)) }
                            page = .pad(id)
                        }
                    }
            }
            Section("Shapes") {
                row("Your shapes", "scribble").tag(SettingsView.Page.shapes)
            }
            Section("Rim") {
                row("Settings", "gearshape").tag(SettingsView.Page.settings)
                row("How to use", "questionmark.circle").tag(SettingsView.Page.guide)
            }
        }
    }

    private func row(_ title: String, _ symbol: String) -> some View {
        Label { Text(title) } icon: { Image(systemName: symbol) }.listItemTint(.rim)
    }
}

extension Notification.Name {
    /// Turns an open window to another page.
    static let showPage = Notification.Name("RimShowPage")
}

struct AppIcon: View {
    let bundleID: String
    let size: Double

    var body: some View {
        if let icon = InstalledApp.icon(bundleID) {
            Image(nsImage: icon).resizable().frame(width: size, height: size)
        } else {
            Image(systemName: "app.dashed").font(.system(size: size * 0.8)).foregroundStyle(.secondary)
                .frame(width: size, height: size)
        }
    }
}

/// Open apps first, then everything installed.
struct AppPicker: View {
    let exclude: Set<String>
    let onPick: (String) -> Void
    @State private var search = ""
    @State private var open: [String] = []
    @State private var installed: [String] = []

    var body: some View {
        VStack(spacing: 0) {
            TextField("Search apps", text: $search).textFieldStyle(.roundedBorder).multilineTextAlignment(.leading).padding(12)
            Divider()
            List {
                section("Open now", open)
                section("Installed", installed)
            }
            .listStyle(.inset)
            .scrollContentBackground(.hidden)
        }
        .frame(width: 280, height: 380)
        .task {
            open = NSWorkspace.shared.runningApplications
                .filter { $0.activationPolicy == .regular }
                .compactMap(\.bundleIdentifier)
                .filter { !exclude.contains($0) && $0 != Bundle.main.bundleIdentifier }
            installed = InstalledApp.all().filter { !exclude.contains($0) && !open.contains($0) }
        }
    }

    @ViewBuilder private func section(_ title: String, _ apps: [String]) -> some View {
        let shown = apps.filter { search.isEmpty || InstalledApp.name($0).localizedCaseInsensitiveContains(search) }
        if !shown.isEmpty {
            Section(title) {
                ForEach(shown, id: \.self) { bundleID in
                    PickerRow(title: InstalledApp.name(bundleID), detail: nil) {
                        AppIcon(bundleID: bundleID, size: 20)
                    } action: {
                        onPick(bundleID)
                    }
                }
            }
        }
    }
}

struct PickerRow<Icon: View>: View {
    let title: String
    let detail: String?
    @ViewBuilder let icon: Icon
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                icon.frame(width: 22)
                Text(title).lineLimit(1)
                Spacer(minLength: 12)
                if let detail { Text(detail).foregroundStyle(.secondary) }
            }
            .padding(.horizontal, 6)
            .padding(.vertical, 4)
            .contentShape(.rect)
            .background(.primary.opacity(isHovered ? 0.08 : 0), in: .rect(cornerRadius: 5))
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .listRowSeparator(.hidden)
    }
}
