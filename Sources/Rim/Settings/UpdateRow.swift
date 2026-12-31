import RimCore
import SwiftUI

struct UpdateRow: View {
    enum Answer { case notAsked, checking, upToDate, failed }
    let updates: Updates
    @State private var answer = Answer.notAsked

    var body: some View {
        HStack(spacing: 12) {
            SettingLabel("Updates", message)
            Spacer()
            if let version = updates.available {
                Link("Get Rim \(version.description)", destination: AboutRim.website)
            } else {
                Button("Check for updates", action: check).disabled(answer == .checking)
            }
        }
        Toggle(isOn: Bindable(updates).isAutomatic) {
            SettingLabel("Check every week", "New versions show here and in Rim's menu. Rim never installs anything by itself.")
        }
    }

    private var message: String {
        if let version = updates.available { return "Rim \(version) is out. You have \(Updates.installed)." }
        return switch answer {
        case .notAsked: "You have Rim \(Updates.installed)."
        case .checking: "Checking…"
        case .upToDate: "You have the newest version."
        case .failed: "Couldn't reach Rim's website. Check your connection and try again."
        }
    }

    private func check() {
        answer = .checking
        Task {
            do {
                try await updates.check()
                answer = .upToDate
            } catch {
                answer = .failed
            }
        }
    }
}
