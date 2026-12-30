import SwiftUI

/// Apps where the key does nothing and the trackpad stays normal.
struct IgnoredApps: View {
    @Bindable var preferences: Preferences
    @State private var isAdding = false

    var body: some View {
        HStack {
            SettingLabel("Leave apps alone", "Rim does nothing in these, for example games and drawing apps")
            Spacer()
            Button("Add app…") { isAdding = true }
                .popover(isPresented: $isAdding, arrowEdge: .bottom) {
                    AppPicker(exclude: Set(preferences.ignoredApps)) { app in
                        isAdding = false
                        preferences.ignoredApps.append(app)
                    }
                }
        }
        ForEach(preferences.ignoredApps, id: \.self) { app in
            HStack(spacing: 8) {
                AppIcon(bundleID: app, size: 20)
                Text(InstalledApp.name(app))
                Spacer()
                Button("Remove") { preferences.ignoredApps.removeAll { $0 == app } }.accessibilityLabel("Remove \(InstalledApp.name(app))")
            }
        }
    }
}
