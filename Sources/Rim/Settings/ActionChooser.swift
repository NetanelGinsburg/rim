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
    @State private var isTyping = false
    @State private var text = ""
    @State private var answer = Answer.none
    @State private var asking: Task<Void, Never>?

    private enum Answer: Equatable {
        case none, thinking, searchingWeb, failed, searchLimit
        case found(ShortcutMaker.Result)
    }
    private let canAsk = Suggester.isAvailable

    private var openApp: NSRunningApplication? {
        apps.lazy.compactMap { NSRunningApplication.runningApplications(withBundleIdentifier: $0).first }.first
    }

    var body: some View {
        VStack(spacing: 0) {
            TextField(canAsk ? "Describe it in your own words" : "Search actions", text: $search)
                .onSubmit(submit)
                .textFieldStyle(.roundedBorder).multilineTextAlignment(.leading)
                .aiRim(isThinking, cornerRadius: 6)
                .padding(12)
                .zIndex(1) // the light falls over the list
            Divider()
            List {
                if !meantApps.isEmpty {
                    ForEach(meantApps, id: \.self) { row($0, detail: $0 == meantApps.first ? "↩" : nil) }
                } else if canAsk, !search.isEmpty {
                    suggestions
                }
                if !apps.isEmpty { appSection }
                section("Works everywhere", Command.everywhere)
                if !search.isEmpty { section("Works in most apps", Command.system) }
                section("Open an app", openCommands.filter { !meantApps.contains($0) })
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

    /// "Open Claude" needs no AI, so it shows while typing.
    private var meantApps: [Command] { search.isEmpty ? [] : WishMatch.apps(in: search, among: openCommands) }

    private var isThinking: Bool { answer == .thinking || answer == .searchingWeb }

    private func submit() {
        if let app = meantApps.first { onPick(app) } else { ask() }
    }

    @ViewBuilder private var suggestions: some View {
        switch answer {
        case .none:
            PickerRow(title: "Find or make “\(search)”", detail: "↩") { AISymbol() } action: { ask() }
        case .thinking: waiting("Looking for a match…")
        case .searchingWeb: waiting("Not in the menus. Searching the web…")
        case .failed:
            Text("That didn't work. Check your internet connection, or say it another way.").foregroundStyle(.secondary).padding(6)
        case .searchLimit:
            Text("The free web search is used up for now. Try again later, or record the shortcut below.").foregroundStyle(.secondary).padding(6)
        case .found(let result):
            Section {
                if result.commands.isEmpty {
                    Text("No shortcut found for that. Say it another way, or record one below.")
                        .foregroundStyle(.secondary)
                        .padding(6)
                }
                ForEach(result.commands, id: \.self) { row($0) }
            } footer: {
                if result.isUnsure {
                    Text("Not sure about this one. These come closest.").font(.callout).foregroundStyle(.secondary)
                } else if result.isFromWeb, !result.commands.isEmpty {
                    Text("Found on the web. Try it once to check that it's right.").font(.callout).foregroundStyle(.secondary)
                }
            }
        }
    }

    private func waiting(_ text: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 8) {
                AISymbol(isWorking: true).frame(width: 22)
                Text(text).foregroundStyle(.secondary)
            }
            .padding(6)
            AIPlaceholderRows()
        }
        .listRowSeparator(.hidden)
    }

    private func ask() {
        let wish = search.trimmingCharacters(in: .whitespacesAndNewlines)
        guard canAsk, !wish.isEmpty else { return }
        asking?.cancel()
        answer = .thinking
        let app = apps.first.map(InstalledApp.name)
        let extras = PadLibrary.standard.pad(for: apps.first).buttons
        let offered = extras + Command.everywhere + menu + Command.system + openCommands
        asking = Task {
            var new = Answer.failed
            do {
                new = .found(try await ShortcutMaker.make(wish, app: app, from: offered) {
                    if !Task.isCancelled { answer = .searchingWeb }
                })
            } catch PadResearch.Failure.searchLimit {
                new = .searchLimit
            } catch {}
            guard !Task.isCancelled else { return }
            answer = new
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
        let shown = commands.filter { search.isEmpty || WishMatch.fits(search, $0.title) }
        if !shown.isEmpty {
            Section(title) {
                ForEach(shown, id: \.self) { row($0) }
            }
        }
    }

    private func row(_ command: Command, detail: String? = nil) -> some View {
        PickerRow(title: command.title, detail: detail ?? command.action.shortcut) {
            if case .openApp(let bundleID) = command.action {
                AppIcon(bundleID: bundleID, size: 20)
            } else {
                Image(systemName: command.symbol)
            }
        } action: {
            onPick(command)
        }
    }

    private func useText() { if !text.isEmpty { onPick(.typing(text)) } }

    private var recorder: some View {
        HStack {
            if isRecording {
                Text("Press the shortcut now")
                Spacer()
                Button("Cancel") { isRecording = false }
            } else if isTyping {
                TextField("Text", text: $text, prompt: Text("What to type"))
                    .labelsHidden()
                    .textFieldStyle(.roundedBorder)
                    .multilineTextAlignment(.leading)
                    .onSubmit(useText)
                Button("Cancel") { isTyping = false }
                Button("Use", action: useText).disabled(text.isEmpty)
            } else {
                Text("Not in the list?").foregroundStyle(.secondary)
                Spacer()
                Button("Type text…") { isTyping = true }
                Button("Record shortcut…") { isRecording = true }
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
