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
                    Picker(selection: $preferences.holdKey) {
                        ForEach(HoldKey.allCases, id: \.self) { Text($0.name) }
                    } label: {
                        SettingLabel("Hold", "The key that turns the edges into controls")
                    }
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
                }
                Section("On your Mac") {
                    Toggle(isOn: $preferences.showsNotch) {
                        SettingLabel("Show controls under the notch", "You feel the ticks either way")
                    }
                    LoginToggle()
                    Toggle(isOn: Bindable(controller).isPaused) {
                        SettingLabel("Pause Rim", "Leaves the trackpad completely normal")
                    }
                }
            }
            .formStyle(.grouped)
        }
        .frame(maxHeight: .infinity, alignment: .top)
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
