import AppKit
import RimCore
#if canImport(FoundationModels)
import FoundationModels
#endif

/// Finds commands that fit a description, with the model built into macOS. Nothing leaves the Mac.
/// It can only pick from the commands it is given, so it can't invent a shortcut.
enum Suggester {
    /// The model reads about 4,000 tokens at once; longer menus are cut.
    private static let limit = 230

    private static let nothing = "None of these"

    static var isAvailable: Bool {
        #if canImport(FoundationModels)
        if #available(macOS 26, *) { return SystemLanguageModel.default.isAvailable }
        #endif
        return false
    }

    /// Loads the model early, so the first answer doesn't wait for it.
    static func prepare() {
        #if canImport(FoundationModels)
        if #available(macOS 26, *), isAvailable { LanguageModelSession().prewarm() }
        #endif
    }

    /// Best match first, at most three. Empty when nothing fits.
    static func commands(for wish: String, app: String?, from commands: [Command]) async throws -> [Command] {
        try await matches(for: wish, app: app, from: commands).sure
    }

    /// `unsure` are the ones that came to mind first but didn't pass the second look.
    static func matches(for wish: String, app: String?, from commands: [Command]) async throws -> (sure: [Command], unsure: [Command]) {
        #if canImport(FoundationModels)
        guard #available(macOS 26, *) else { return ([], []) }
        // The answer can only be one of these names, so the model can't make one up.
        var offered: [String: Command] = [:]
        var names: [String] = []
        for command in commands.prefix(limit) where offered[describe(command)] == nil {
            offered[describe(command)] = command
            names.append(describe(command))
        }
        guard !names.isEmpty else { return ([], []) }
        let name = DynamicGenerationSchema(name: "Command", anyOf: names + [nothing])
        let schema = try GenerationSchema(root: DynamicGenerationSchema(name: "Picks", properties: [
            .init(name: "goal", description: "In English, what the person wants to happen",
                  schema: DynamicGenerationSchema(type: String.self)),
            .init(name: "best", description: "The command that does this", schema: name),
            .init(name: "others", description: "Other commands that also do this, if any",
                  schema: DynamicGenerationSchema(arrayOf: name, maximumElements: 2)),
        ]), dependencies: [])
        let session = LanguageModelSession(instructions: """
            A person describes, in any language, what a shortcut button\(app.map { " in \($0)" } ?? " on a Mac") should \
            do. Find the command that does it. Match the meaning, not the exact words: "make it \
            louder" is to raise the volume, and "throw this out" is to delete. If no command really does it, answer "\(nothing)".

            Commands:
            \(names.joined(separator: "\n"))
            """)
        let answer = try await session.respond(
            to: wish, schema: schema, options: GenerationOptions(temperature: 0)).content
        let best = try answer.value(String.self, forProperty: "best")
        let others = (try? answer.value([String].self, forProperty: "others")) ?? []
        let candidates = ([best] + others).reduce(into: [String]()) { if offered[$1] != nil, !$0.contains($1) { $0.append($1) } }
        let checked = try await withThrowingTaskGroup(of: (String, Bool).self) { group in
            for candidate in candidates { group.addTask { (candidate, try await fits(candidate, wish: wish, app: app)) } }
            return try await group.reduce(into: [:]) { $0[$1.0] = $1.1 }
        }
        return (candidates.filter { checked[$0] == true }.compactMap { offered[$0] }, candidates.filter { checked[$0] != true }.compactMap { offered[$0] })
        #else
        return ([], [])
        #endif
    }

    /// Picking from a long list makes the model guess. Asked about one command alone, it is much stricter.
    #if canImport(FoundationModels)
    @available(macOS 26, *)
    private static func fits(_ command: String, wish: String, app: String?) async throws -> Bool {
        let schema = try GenerationSchema(root: DynamicGenerationSchema(name: "Check", properties: [
            .init(name: "effect", description: "What the command does, in a few words",
                  schema: DynamicGenerationSchema(type: String.self)),
            .init(name: "fits", description: "Whether that gives the person what they asked for",
                  schema: DynamicGenerationSchema(type: Bool.self)),
        ]), dependencies: [])
        let session = LanguageModelSession(instructions: """
            You check whether a menu command\(app.map { " in \($0)" } ?? "") does what a person asked for. \
            A command that is only related to it does not fit.
            """)
        return try await session.respond(
            to: "Asked for: \(wish)\nCommand: \(command)", schema: schema, options: GenerationOptions(temperature: 0))
            .content.value(Bool.self, forProperty: "fits")
    }
    #endif

    /// "(music)" helps the model connect "play a song" to Spotify.
    private static func kind(of bundleID: String) -> String {
        guard let url = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleID),
              let category = Bundle(url: url)?.infoDictionary?["LSApplicationCategoryType"] as? String,
              let kind = category.split(separator: ".").last else { return "" }
        return " (\(kind.replacingOccurrences(of: "-", with: " ")))"
    }

    /// Short names like "Left half" mean little without the app around them.
    private static func describe(_ command: Command) -> String {
        switch command.action {
        case .windowLeft: "Move the window to the left half of the screen"
        case .windowRight: "Move the window to the right half of the screen"
        case .screenshotAndPaste: "Take a screenshot and paste it here"
        case .openApp(let bundleID): "Open the app \(command.title)\(kind(of: bundleID))"
        case .type(let text): "Type the text \(text)"
        case .sleepDisplay: "Turn off the screen"
        case .keys:
            switch command.title {
            case "Screenshot": "Take a screenshot of part of the screen and save it"
            case "Record": "Record a video of the screen"
            case "Stop": "Press Escape: stop or cancel"
            case "Copy link": "Copy the address of this web page"
            default: command.title
            }
        }
    }
}
