import Foundation
import RimCore

/// Compares this copy of Rim with the version named on the website, once a week and when someone presses the button.
/// It only reads one small file, and never downloads anything.
@MainActor @Observable
final class Updates {
    static let installed = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""

    /// Turned off in the settings. Then Rim checks only when the button is pressed.
    var isAutomatic: Bool { didSet { defaults?.set(isAutomatic, forKey: "checksForUpdates") } }
    /// The newest version seen on the website.
    private var newest: AppVersion? { didSet { defaults?.set(newest?.description, forKey: "newestVersion") } }
    @ObservationIgnored private var lastCheck: Date { didSet { defaults?.set(lastCheck, forKey: "lastUpdateCheck") } }
    private let defaults: UserDefaults?

    /// Set when the website has a newer version than this copy.
    var available: AppVersion? {
        guard let newest, let installed = AppVersion(Self.installed), installed < newest else { return nil }
        return newest
    }

    init(defaults: UserDefaults?) {
        self.defaults = defaults
        isAutomatic = defaults?.object(forKey: "checksForUpdates") as? Bool ?? true
        newest = defaults?.string(forKey: "newestVersion").flatMap(AppVersion.init)
        // The first check comes a week after the first launch, so there's time to turn it off.
        let last = defaults?.object(forKey: "lastUpdateCheck") as? Date
        lastCheck = last ?? .now
        if last == nil { defaults?.set(lastCheck, forKey: "lastUpdateCheck") }
    }

    /// A new version only shows in Rim's menu and window, never over other apps.
    func run() async {
        while !Task.isCancelled {
            // Offline isn't counted as a check, so it's tried again in an hour.
            if isAutomatic, UpdateSchedule.isDue(lastCheck: lastCheck, now: .now) { try? await check() }
            try? await Task.sleep(for: .seconds(60 * 60))
        }
    }

    func check() async throws {
        struct Latest: Decodable { var version: String }
        var request = URLRequest(
            url: AboutRim.website.appending(path: "latest.json"), cachePolicy: .reloadIgnoringLocalCacheData, timeoutInterval: 15)
        // Without this, macOS adds its own version and Rim's.
        request.setValue("Rim", forHTTPHeaderField: "User-Agent")
        let (data, response) = try await URLSession(configuration: .ephemeral).data(for: request)
        guard (response as? HTTPURLResponse)?.statusCode == 200,
              let version = AppVersion(try JSONDecoder().decode(Latest.self, from: data).version)
        else { throw URLError(.badServerResponse) }
        newest = version
        lastCheck = .now
    }
}
