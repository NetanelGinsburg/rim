import Foundation
import RimCore
#if canImport(FoundationModels)
import FoundationModels
#endif

/// Turns a description into something to press: a known command, several in a row, text to type, or a shortcut from the web.
/// The AI only understands the words. Every key comes from a menu, from Rim's own list, or from a website.
enum ShortcutMaker {
    struct Result: Equatable, Sendable {
        var commands: [Command]
        /// Websites can be wrong or out of date, so the user is told.
        var isFromWeb = false
        /// Nothing really fits. These are the closest.
        var isUnsure = false
    }

    struct Wish: Equatable, Sendable {
        enum Kind: String, CaseIterable { case one = "one command", several = "several commands in a row" }
        var kind = Kind.one
        /// In English, for searching.
        var goal: String
        var name = ""
        var steps: [String] = []
    }

    static func make(
        _ wish: String, app: String?, from known: [Command], onWebSearch: @MainActor @Sendable () -> Void
    ) async throws -> Result {
        if let stroke = KeyStroke(spelledIn: wish) {
            let same = known.first { $0.action == .keys([stroke]) }
            return Result(commands: [same ?? Command(stroke.label, "command", .keys([stroke]))])
        }
        // Words to type stay on the Mac: they may be private, so nothing after this may search the web.
        if let text = Command.wordsToType(in: wish) {
            let found = (try? await Suggester.commands(for: wish, app: app, from: known)) ?? []
            return Result(commands: [.typing(text)] + found)
        }
        let apps = WishMatch.apps(in: wish, among: known.filter { if case .openApp = $0.action { true } else { false } })
        if !apps.isEmpty { return Result(commands: apps) }
        // The model sometimes trips over a sentence. The plain search still works then.
        async let understood = try? understand(wish, app: app)
        let (found, unsure) = try await Suggester.matches(for: wish, app: app, from: known)
        let meaning = await understood ?? Wish(goal: wish)
        try Task.checkCancellation()
        if let command = try await sequence(meaning, app: app, from: known) {
            return Result(commands: meaning.kind == .several ? [command] + found : found + [command])
        }
        if !found.isEmpty { return Result(commands: found) }
        try Task.checkCancellation()
        await onWebSearch()
        do {
            let online = try await online(meaning, for: wish, app: app)
            if !online.isEmpty || unsure.isEmpty { return Result(commands: online, isFromWeb: true) }
        } catch {
            // Without the web, the closest commands still help more than an error.
            try Task.checkCancellation()
            if unsure.isEmpty { throw error }
        }
        return Result(commands: unsure, isUnsure: true)
    }

    private static func sequence(_ wish: Wish, app: String?, from known: [Command]) async throws -> Command? {
        guard wish.steps.count > 1 else { return nil }
        var commands: [Command] = []
        for step in wish.steps {
            let same = known.first { $0.title.lowercased() == step.lowercased() }
            guard let command = if let same { same } else { try await Suggester.commands(for: step, app: app, from: known).first } else { return nil }
            if !commands.contains(command) { commands.append(command) }
        }
        return .sequence(commands)
    }

    private static func online(_ meaning: Wish, for wish: String, app: String?) async throws -> [Command] {
        let pages: [WebNotes.Page]
        do {
            pages = try await WebSearch.pages("\(app ?? "macOS") Mac keyboard shortcut \(meaning.goal)", shortcuts: 1)
        } catch PadResearch.Failure.nothingFound {
            return []
        }
        let found = ShortcutList.read(pages).map { item in
            // "Mac: Press" is a piece of a sentence, not a name.
            let isName = !item.name.contains(":") && !item.name.lowercased().contains("press")
            return Command(isName || meaning.name.isEmpty ? item.name : meaning.name, SymbolGuess.symbol(for: item.name), .keys([item.stroke]))
        }
        // Compared with the user's own words: the goal may be a wrong translation.
        return try await Suggester.commands(for: wish, app: app, from: found)
    }

    static func understand(_ wish: String, app: String?) async throws -> Wish {
        #if canImport(FoundationModels)
        guard #available(macOS 26, *) else { return Wish(goal: wish) }
        let text = DynamicGenerationSchema(type: String.self)
        let schema = try GenerationSchema(root: DynamicGenerationSchema(name: "Wish", properties: [
            .init(name: "goal", description: "In English, what should happen, in two to five words", schema: text),
            .init(name: "kind", description: "What the button has to do",
                  schema: DynamicGenerationSchema(name: "Kind", anyOf: Wish.Kind.allCases.map(\.rawValue))),
            .init(name: "name", description: "A name for the button, at most three words, in the person's language", schema: text),
            .init(name: "steps", description: "Only for several commands: each one in order, in English. Otherwise empty",
                  schema: DynamicGenerationSchema(arrayOf: text, maximumElements: 4)),
        ]), dependencies: [])
        let session = LanguageModelSession(instructions: """
            A person describes, in any language, what a button\(app.map { " in \($0)" } ?? " on a Mac") should do. Work out what they mean.

            - "\(Wish.Kind.one.rawValue)": almost always, also when the sentence is long.
            - "\(Wish.Kind.several.rawValue)": only if they ask for different things one after the other. \
            "Select everything and copy it" and "תבחר הכל ותעתיק" are "select all", then "copy".
            """)
        let answer = try await session.respond(
            to: wish, schema: schema, options: GenerationOptions(temperature: 0, maximumResponseTokens: 300)).content
        var result = Wish(goal: try answer.value(String.self, forProperty: "goal"))
        result.kind = Wish.Kind(rawValue: try answer.value(String.self, forProperty: "kind")) ?? .one
        result.name = String((try answer.value(String.self, forProperty: "name")).prefix(28))
        result.steps = try answer.value([String].self, forProperty: "steps")
        return result
        #else
        return Wish(goal: wish)
        #endif
    }
}
