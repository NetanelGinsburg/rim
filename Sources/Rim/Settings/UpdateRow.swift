import RimCore
import SwiftUI

/// Compares this copy of Rim with the version named on the website. Runs only when someone presses the button.
enum UpdateCheck {
    static let installed = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""

    static func newest() async throws -> AppVersion {
        struct Latest: Decodable { var version: String }
        let request = URLRequest(
            url: AboutRim.website.appending(path: "latest.json"), cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        let (data, response) = try await URLSession(configuration: .ephemeral).data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200,
              let version = AppVersion(try JSONDecoder().decode(Latest.self, from: data).version)
        else { throw URLError(.badServerResponse) }
        return version
    }
}

struct UpdateRow: View {
    enum Answer { case notAsked, checking, upToDate, newer(AppVersion), failed }
    @State private var answer = Answer.notAsked

    var body: some View {
        HStack(spacing: 12) {
            SettingLabel("Updates", message)
            Spacer()
            if case .newer(let version) = answer {
                Link("Get Rim \(version.description)", destination: AboutRim.website)
            } else {
                Button("Check for updates", action: check).disabled(isChecking)
            }
        }
    }

    private var isChecking: Bool { if case .checking = answer { true } else { false } }

    private var message: String {
        switch answer {
        case .notAsked: "Rim checks only when you press the button."
        case .checking: "Checking…"
        case .upToDate: "You have the newest version."
        case .newer(let version): "Rim \(version) is out. You have \(UpdateCheck.installed)."
        case .failed: "Couldn't reach Rim's website. Check your connection and try again."
        }
    }

    private func check() {
        answer = .checking
        Task {
            do {
                let newest = try await UpdateCheck.newest()
                answer = AppVersion(UpdateCheck.installed).map { $0 < newest } ?? false ? .newer(newest) : .upToDate
            } catch {
                answer = .failed
            }
        }
    }
}
