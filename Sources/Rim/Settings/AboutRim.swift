import SwiftUI

/// Who made Rim, and what people may do with it.
struct AboutRim: View {
    let updates: Updates
    @Environment(\.openURL) private var openURL
    static let author = "Netanel Ginsburg"

    nonisolated static let website = URL(string: "https://rim-mac.vercel.app")!
    static let support = website.appending(path: "support")
    /// Goes straight to the donation page. The website decides which one, so it can change without a new version of Rim.
    static let coffee = website.appending(path: "coffee")

    static let email = "netanelginsburg102@gmail.com"
    /// An email that asks the right questions and names the versions. The user sees all of it before sending.
    static var report: URL {
        let system = ProcessInfo.processInfo.operatingSystemVersion
        var link = URLComponents()
        link.scheme = "mailto"
        link.path = email
        link.queryItems = [
            URLQueryItem(name: "subject", value: "A problem with Rim"),
            URLQueryItem(name: "body", value: """
                What went wrong?


                What were you doing, and in which app?


                Rim \(Updates.installed), macOS \(system.majorVersion).\(system.minorVersion).\(system.patchVersion), \(macModel)
                """),
        ]
        return link.url!
    }

    /// Such as Mac17,3. It says which trackpad the Mac has.
    private static var macModel: String {
        var size = 0
        sysctlbyname("hw.model", nil, &size, nil, 0)
        var model = [UInt8](repeating: 0, count: size)
        guard sysctlbyname("hw.model", &model, &size, nil, 0) == 0 else { return "unknown Mac" }
        return String(decoding: model.prefix { $0 != 0 }, as: UTF8.self)
    }

    var body: some View {
        HStack(spacing: 12) {
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 40, height: 40).accessibilityHidden(true)
            SettingLabel("Rim \(Updates.installed)", "Made by \(Self.author)")
            Spacer()
            Link("Website", destination: Self.website)
            TermsButton()
        }
        UpdateRow(updates: updates)
        HStack(spacing: 12) {
            SettingLabel("Something not working?", "Opens an email to \(Self.email). You send it yourself.")
            Spacer()
            Button("Report a problem") { openURL(Self.report) }
        }
        HStack(spacing: 12) {
            SettingLabel("Support Rim", "Rim is free. If it helps you, you can support my work.")
            Spacer()
            Button("Support me") { openURL(Self.support) }
        }
    }
}

struct TermsButton: View {
    @State private var isShown = false

    var body: some View {
        Button("Terms of use…") { isShown = true }
            .sheet(isPresented: $isShown) { TermsSheet { isShown = false } }
    }
}

/// The license in plain words, then the license itself.
struct TermsSheet: View {
    let onClose: () -> Void

    private static let terms = [
        ("Free to use", "You can use, copy, change and share Rim for free."),
        ("Keep the credit", "Rim was made by \(AboutRim.author). If you share Rim, or something made from its code, keep the copyright line and the license below with it."),
        ("No guarantee", "Rim comes as it is. It presses shortcuts in your other apps, so try a new control on something unimportant first. \(AboutRim.author) isn't responsible if something goes wrong."),
        ("Other services", "Searching for controls uses websites, and an AI you connect is run by another company. Their own terms apply to them."),
        ("Other names", "App names and logos belong to their owners. Rim isn't connected to them or to Apple. The AI logos come from Lobe Icons (MIT License, © 2023 LobeHub)."),
    ]

    /// The same file as in the project, copied into the app when it's built.
    private static let license = Bundle.main.url(forResource: "LICENSE", withExtension: "txt").flatMap { try? String(contentsOf: $0, encoding: .utf8) }

    var body: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Terms of use").font(.title2.weight(.semibold))
                        Text("© 2026 \(AboutRim.author)").foregroundStyle(.secondary)
                    }
                    ForEach(Self.terms, id: \.0) { title, text in
                        VStack(alignment: .leading, spacing: 2) {
                            Text(title).font(.headline)
                            Text(text)
                        }
                    }
                    if let license = Self.license {
                        Divider()
                        Text("This is the license itself. If the summary above says something else, the license counts.").foregroundStyle(.secondary)
                        Text(license).font(.callout).textSelection(.enabled)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(24)
            }
            Divider()
            HStack {
                Spacer()
                Button("Done", action: onClose).keyboardShortcut(.defaultAction)
            }
            .padding(16)
        }
        .frame(width: 480, height: 540)
    }
}
