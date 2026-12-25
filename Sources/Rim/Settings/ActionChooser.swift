import AppKit
import RimCore
import SwiftUI

/// Pick what happens: a ready-made action, a command from the app's own menus, another app, or a recorded shortcut.
struct ActionChooser: View {
    let command: Command
    let apps: [String]
    let onPick: (Command) -> Void
    @State private var isOpen = false

    var body: some View {
        Button { isOpen = true } label: {
            HStack(spacing: 6) {
                Image(systemName: command.symbol)
                Text(command.title)
                if let shortcut = command.action.shortcut { Text(shortcut).foregroundStyle(.secondary) }
                Image(systemName: "chevron.up.chevron.down").font(.caption2).foregroundStyle(.secondary)
            }
        }
        .popover(isPresented: $isOpen) {
            ActionList(apps: apps) { picked in
                isOpen = false
                onPick(picked)
            }
        }
    }
}

private struct ActionList: View {
    let apps: [String]
    let onPick: (Command) -> Void
    @State private var search = ""
    @State private var menu: [Command] = []
    @State private var isReading = false
    @State private var installed: [String] = []
    @State private var isRecording = false
    @State private var answer = Answer.none
    @State private var asking: Task<Void, Never>?

    private enum Answer: Equatable {
        case none, thinking, failed
        case found([Command])
    }
    private let canAsk = Suggester.isAvailable

    private var openApp: NSRunningApplication? {
        apps.lazy.compactMap { NSRunningApplication.runningApplications(withBundleIdentifier: $0).first }.first
    }

    var body: some View {
        VStack(spacing: 0) {
            TextField(canAsk ? "Describe what you want" : "Search actions", text: $search)
                .onSubmit(ask)
                .textFieldStyle(.roundedBorder).multilineTextAlignment(.leading).padding(12)
            Divider()
            List {
                if canAsk, !search.isEmpty { suggestions }
                if !apps.isEmpty { appSection }
                section("Works everywhere", Command.everywhere)
                section("Open an app", openCommands)
            }
            .listStyle(.inset)
            .scrollContentBackground(.hidden)
            Divider()
            recorder.padding(12)
        }
        .frame(width: 340, height: 420)
        .onChange(of: search) {
            asking?.cancel()
            answer = .none
        }
        .task {
            installed = InstalledApp.all()
            Suggester.prepare()
            guard let openApp else { return }
            isReading = true
            menu = await MenuReader.commands(of: openApp.processIdentifier)
            isReading = false
        }
    }

    private var openCommands: [Command] {
        installed.map { Command(InstalledApp.name($0), "arrow.up.forward.app", .openApp(bundleID: $0)) }
    }

    @ViewBuilder private var suggestions: some View {
        switch answer {
        case .none:
            PickerRow(title: "Find what fits “\(search)”", detail: "↩") { Image(systemName: "sparkle.magnifyingglass") } action: { ask() }
        case .thinking:
            HStack(spacing: 8) {
                ProgressView().controlSize(.small)
                Text("Looking for a match…").foregroundStyle(.secondary)
            }
            .padding(6)
        case .failed:
            Text("That didn't work. Try saying it another way.").foregroundStyle(.secondary).padding(6)
        case .found(let commands):
            Section {
                if commands.isEmpty {
                    Text("Nothing here does that. If the app has a shortcut for it, record it below.")
                        .foregroundStyle(.secondary)
                        .padding(6)
                }
                ForEach(commands, id: \.self) { row($0) }
            }
        }
    }

    private func ask() {
        let wish = search.trimmingCharacters(in: .whitespacesAndNewlines)
        guard canAsk, !wish.isEmpty else { return }
        asking?.cancel()
        answer = .thinking
        let app = apps.first.map(InstalledApp.name)
        let extras = PadLibrary.standard.pad(for: apps.first).buttons
        let offered = extras + Command.everywhere + menu + openCommands
        asking = Task {
            let found = try? await Suggester.commands(for: wish, app: app, from: offered)
            guard !Task.isCancelled else { return }
            answer = found.map(Answer.found) ?? .failed
        }
    }

    @ViewBuilder private var appSection: some View {
        let name = InstalledApp.name(openApp?.bundleIdentifier ?? apps[0])
        if menu.isEmpty {
            Section("From \(name)'s menus") {
                Text(isReading ? "Reading the menus…"
                    : openApp == nil ? "Open \(name) to see its commands here."
                    : "\(name) shows no shortcuts in its menus. Record one below.")
                    .foregroundStyle(.secondary)
                    .listRowSeparator(.hidden)
            }
        } else {
            section("From \(name)'s menus", menu)
        }
    }

    @ViewBuilder private func section(_ title: String, _ commands: [Command]) -> some View {
        let shown = commands.filter { search.isEmpty || $0.title.localizedCaseInsensitiveContains(search) }
        if !shown.isEmpty {
            Section(title) {
                ForEach(shown, id: \.self) { row($0) }
            }
        }
    }

    private func row(_ command: Command) -> some View {
        PickerRow(title: command.title, detail: command.action.shortcut) {
            if case .openApp(let bundleID) = command.action {
                AppIcon(bundleID: bundleID, size: 20)
            } else {
                Image(systemName: command.symbol)
            }
        } action: {
            onPick(command)
        }
    }

    private var recorder: some View {
        HStack {
            if isRecording {
                Text("Press the shortcut now")
                Spacer()
                Button("Cancel") { isRecording = false }
            } else {
                Text("Not in the list?").foregroundStyle(.secondary)
                Spacer()
                Button("Record a shortcut…") { isRecording = true }
            }
        }
        .background {
            if isRecording {
                KeyRecorder { stroke in
                    isRecording = false
                    onPick(Command(stroke.label, "command", .keys([stroke])))
                }
            }
        }
    }
}

/// Catches the next key press, before menus or text fields react to it.
private struct KeyRecorder: NSViewRepresentable {
    let onRecord: (KeyStroke) -> Void

    final class Coordinator { var monitor: Any? }
    func makeCoordinator() -> Coordinator { Coordinator() }

    func makeNSView(context: Context) -> NSView {
        let onRecord = onRecord
        context.coordinator.monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
            var modifiers: KeyStroke.Modifiers = []
            if event.modifierFlags.contains(.command) { modifiers.insert(.command) }
            if event.modifierFlags.contains(.shift) { modifiers.insert(.shift) }
            if event.modifierFlags.contains(.option) { modifiers.insert(.option) }
            if event.modifierFlags.contains(.control) { modifiers.insert(.control) }
            let stroke = KeyStroke(KeyStroke.Key(rawValue: event.keyCode), modifiers)
            DispatchQueue.main.async { onRecord(stroke) }
            return nil
        }
        return NSView()
    }

    func updateNSView(_ view: NSView, context: Context) {}

    static func dismantleNSView(_ view: NSView, coordinator: Coordinator) {
        if let monitor = coordinator.monitor { NSEvent.removeMonitor(monitor) }
    }
}
