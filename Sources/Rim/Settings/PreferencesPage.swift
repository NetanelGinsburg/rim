import RimCore
import ServiceManagement
import SwiftUI

struct PreferencesPage: View {
    let controller: Controller

    var body: some View {
        @Bindable var preferences = controller.preferences
        VStack(alignment: .leading, spacing: 0) {
            Text("Settings").font(.title2.weight(.semibold)).padding(.horizontal, 24).padding(.top, 4)
            Form {
                Section("Trackpad") {
                    HoldKeyPicker(preferences: preferences)
                    HapticsPicker(preferences: preferences)
                    LabeledContent {
                        HStack {
                            Slider(
                                value: Binding { preferences.edge } set: { preferences.edge = $0.rounded() },
                                in: PadEngine.edgeRange)
                                .frame(width: 180)
                            Text("\(preferences.edge.formatted()) mm").monospacedDigit().frame(width: 56, alignment: .trailing)
                        }
                    } label: {
                        SettingLabel("Edge width", "Wider is easier to hit, narrower leaves more normal trackpad")
                    }
                    Picker(selection: $preferences.speed) {
                        Text("Slow").tag(SlideSpeed.slow)
                        Text("Normal").tag(SlideSpeed.normal)
                        Text("Fast").tag(SlideSpeed.fast)
                    } label: {
                        SettingLabel("Slide speed", "Faster takes less finger movement for each step")
                    }
                    Toggle(isOn: $preferences.drawsShapes) {
                        SettingLabel("Draw shapes", "When off, the middle stays a normal trackpad")
                    }
                }
                Section("On your screen") {
                    Toggle(isOn: $preferences.showsEdges) {
                        SettingLabel("Show labels at the screen's edges", "While you hold the key: what each slide does, on the left, right and bottom")
                    }
                    Toggle(isOn: $preferences.showsNotch) {
                        SettingLabel("Show controls under the notch", "You feel the ticks either way")
                    }
                }
                Section("Your AI") { ConnectAgent(controller: controller) }
                Section("On your Mac") {
                    IgnoredApps(preferences: preferences)
                    LoginToggle()
                    Toggle(isOn: Bindable(controller).isPaused) {
                        SettingLabel("Pause Rim", "Leaves the trackpad completely normal")
                    }
                }
                Section("About") { AboutRim(updates: controller.updates) }
            }
            .formStyle(.grouped)
        }
        .frame(maxHeight: .infinity, alignment: .top)
    }
}

struct HoldKeyPicker: View {
    @Bindable var preferences: Preferences

    var body: some View {
        Picker(selection: $preferences.holdKey) {
            ForEach(HoldKey.quiet, id: \.self) { Text($0.name) }
            Section("Two keys together") { ForEach(HoldKey.pairs, id: \.self) { Text($0.name) } }
            Section("Left side") { ForEach(HoldKey.busy, id: \.self) { Text($0.name) } }
        } label: {
            SettingLabel("Hold", HoldKey.busy.contains(preferences.holdKey)
                ? "Rim also wakes when you use this key in a shortcut" : "The key that turns the edges into controls")
        }
    }
}

struct SettingLabel: View {
    let title: String
    let detail: String

    init(_ title: String, _ detail: String) {
        self.title = title
        self.detail = detail
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
            Text(detail).font(.callout).foregroundStyle(.secondary)
        }
    }
}

struct HapticsPicker: View {
    @Bindable var preferences: Preferences

    var body: some View {
        HStack {
            SettingLabel("Vibration", "One tick for every step")
            Spacer()
            Picker("Vibration", selection: $preferences.haptics) {
                Text("Off").tag(HapticStrength.off)
                Text("Light").tag(HapticStrength.light)
                Text("Medium").tag(HapticStrength.medium)
                Text("Strong").tag(HapticStrength.strong)
            }
            .labelsHidden()
            .fixedSize()
        }
        .onChange(of: preferences.haptics) { Haptics.shared.bump() } // so the choice can be felt
    }
}

struct LoginToggle: View {
    @State private var isOn = SMAppService.mainApp.status == .enabled

    var body: some View {
        Toggle("Open at login", isOn: $isOn)
            .onChange(of: isOn) { _, on in
                do {
                    if on { try SMAppService.mainApp.register() } else { try SMAppService.mainApp.unregister() }
                } catch {
                    isOn = SMAppService.mainApp.status == .enabled
                }
            }
    }
}
