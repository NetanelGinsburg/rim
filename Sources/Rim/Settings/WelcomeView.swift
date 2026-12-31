import RimCore
import SwiftUI

/// The introduction on first launch: hello, the permission, the key, trying it, a few settings, controls for a first app, and an AI for all the others.
struct WelcomeView: View {
    enum Step: Int, CaseIterable { case hello, permission, key, practice, options, app, agent, done }

    let controller: Controller
    let onFinish: (Pad.ID) -> Void
    @State var step = Step.hello
    @State private var isGoingBack = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// The pad made for the first app.
    @State var firstPad: Pad.ID?
    @State var firstApp: String?
    /// The search for the first app has ended, however it went.
    @State var hasSearched = false
    /// The first app has its controls. One is enough here, so the page celebrates and only leads on.
    @State var isSetUp = false

    var body: some View {
        VStack(spacing: 0) {
            ZStack { // the old page leaves while the new one comes in
                GeometryReader { area in ScrollView {
                    page
                        .frame(maxWidth: [.permission, .app, .agent].contains(step) ? 600 : 720, alignment: .leading)
                        .padding(.horizontal, 40)
                        .padding(.top, 40)
                        .padding(.bottom, 24)
                        .frame(maxWidth: .infinity, minHeight: area.size.height)
                } }
                .id([step.rawValue, isCelebrating ? 1 : 0]) // each page starts at its top
                .transition(change)
            }
            .clipped()
            Divider()
            footer
        }
        .frame(minWidth: 800, minHeight: 660)
    }

    @ViewBuilder private var page: some View {
        switch step {
        case .hello: HelloStep(controller: controller)
        case .permission: PermissionStep(controller: controller)
        case .key: KeyStep(controller: controller)
        case .practice: TryStep(controller: controller)
        case .options: OptionsStep(controller: controller)
        case .app:
            if isCelebrating, let pad = firstPad.flatMap({ controller.store.library[$0] }) {
                FirstAppDone(controller: controller, pad: pad, app: firstApp.map(InstalledApp.name) ?? pad.name)
            } else {
                FirstAppStep(controller: controller, padID: $firstPad, app: $firstApp, hasSearched: $hasSearched) {
                    isGoingBack = false
                    withAnimation(Self.curve) { isSetUp = true }
                }
            }
        case .agent: AgentStep(controller: controller, firstApp: firstApp.map(InstalledApp.name))
        case .done: DoneStep(controller: controller, pad: firstPad.flatMap { controller.store.library[$0] } ?? controller.store.library.everyday, app: firstApp)
        }
    }

    private var footer: some View {
        HStack {
            if step == .hello {
                Text("Made by \(AboutRim.author)").foregroundStyle(.secondary)
                TermsButton().buttonStyle(.link)
            } else {
                Button("Back") { move(-1) }
            }
            Spacer()
            if step == .done {
                Button("Start using Rim") { onFinish(firstPad ?? controller.store.library.everyday.id) }.keyboardShortcut(.defaultAction)
            } else {
                Button(step == .hello ? "Get started" : needsPermission ? "Not now" : isSkipping ? "Skip" : "Continue") { move(1) }
                    // Until it's given, the main button is the one that gives the permission.
                    .keyboardShortcut(needsPermission ? nil : .defaultAction)
                    .disabled(isWaiting)
                    .help(isWaiting ? "First find the controls for this app" : "")
            }
        }
        .controlSize(.large)
        .overlay { progress }
        .padding(.horizontal, 20)
        .padding(.vertical, 14)
    }

    private static let curve = Animation.timingCurve(0.23, 1, 0.32, 1, duration: 0.3)
    private var isCelebrating: Bool { step == .app && isSetUp }
    private var isWaiting: Bool { step == .app && !hasSearched && !isSetUp }
    private var needsPermission: Bool { step == .permission && controller.status == .needsPermission }
    private var isSkipping: Bool { step == .agent && controller.agents.client == nil }

    private var progress: some View {
        HStack(spacing: 6) {
            ForEach(Step.allCases, id: \.self) { one in
                Capsule()
                    .fill(one.rawValue <= step.rawValue ? AnyShapeStyle(Color.rim) : AnyShapeStyle(.primary.opacity(0.15)))
                    .frame(width: one == step ? 26 : 10, height: 6)
            }
        }
        .accessibilityElement()
        .accessibilityLabel("Step \(step.rawValue + 1) of \(Step.allCases.count)")
    }

    /// Forward comes from the right, back from the left.
    private var change: AnyTransition {
        guard !reduceMotion else { return .opacity }
        let side = isGoingBack ? -1.0 : 1
        return .asymmetric(insertion: .offset(x: 50 * side).combined(with: .opacity), removal: .opacity)
    }

    private func move(_ by: Int) {
        isGoingBack = by < 0
        withAnimation(Self.curve) { step = Step(rawValue: step.rawValue + by) ?? step }
    }
}

private struct StepTitle: View {
    let title: String
    let text: String

    init(_ title: String, _ text: String) {
        self.title = title
        self.text = text
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(title).font(.system(size: 34, weight: .bold))
            Text(text).font(.title3).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
        }
    }
}

// MARK: - Steps

/// One sentence and one big button. Accessibility is the only permission Rim uses.
private struct PermissionStep: View {
    let controller: Controller
    @State private var hasAsked = false

    private var isGiven: Bool { controller.status == .ready }
    private var text: String {
        if isGiven { return "You can continue." }
        if hasAsked { return "In System Settings, turn on Rim. Then come back here." }
        return "Rim never reads what you type in other apps."
    }

    var body: some View {
        VStack(spacing: 0) {
            Image(nsImage: NSApp.applicationIconImage).resizable().frame(width: 128, height: 128).accessibilityHidden(true)
            Text(isGiven ? "Rim is allowed" : "Let Rim press shortcuts for you").font(.system(size: 34, weight: .bold)).padding(.top, 22)
            Text(text).font(.title3).foregroundStyle(.secondary).padding(.top, 8)
            Group {
                if controller.status == .noTrackpad {
                    PermissionNotice(controller: controller)
                } else if isGiven {
                    Image(systemName: "checkmark.circle.fill").font(.system(size: 60)).foregroundStyle(.white, .green).accessibilityHidden(true)
                } else {
                    Button("Allow") {
                        controller.askForPermission()
                        hasAsked = true
                    }
                    .buttonStyle(BigButtonStyle())
                    .keyboardShortcut(.defaultAction)
                }
            }
            .frame(minHeight: 72)
            .padding(.top, 36)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .animation(.easeOut(duration: 0.2), value: isGiven)
        .animation(.easeOut(duration: 0.2), value: hasAsked)
    }
}

private struct BigButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(.system(size: 26, weight: .bold))
            .foregroundStyle(.white)
            .frame(width: 340, height: 72)
            .background(Color.rim, in: .rect(cornerRadius: 18, style: .continuous))
            .contentShape(.rect(cornerRadius: 18, style: .continuous))
            .brightness(configuration.isPressed ? -0.08 : 0)
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.14), value: configuration.isPressed)
    }
}

/// macOS asks for this once. Rim notices by itself when it's given.
struct PermissionNotice: View {
    let controller: Controller

    var body: some View {
        switch controller.status {
        case .needsPermission:
            row("exclamationmark.triangle", "Rim needs your permission", "It lets Rim press shortcuts for you. In System Settings, turn on Rim under Accessibility.") {
                Button("Open System Settings…") { controller.askForPermission() }
            }
        case .noTrackpad:
            row("exclamationmark.triangle", "No vibrating trackpad found", "You can look around, but the edges won't respond on this Mac.") { EmptyView() }
        case .ready:
            EmptyView()
        }
    }

    private func row(_ symbol: String, _ title: String, _ text: String, @ViewBuilder action: () -> some View) -> some View {
        HStack(spacing: 12) {
            Image(systemName: symbol).font(.title2).foregroundStyle(.orange).frame(width: 26)
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.headline)
                Text(text).foregroundStyle(.secondary).fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 12)
            action()
        }
    }
}

/// Controls for a first app. The browser and AI apps come first, because everyone uses them all day.
private struct FirstAppStep: View {
    let controller: Controller
    @Binding var padID: Pad.ID?
    @Binding var app: String?
    @Binding var hasSearched: Bool
    let onSetUp: () -> Void
    @State private var choices: [(app: String, note: String)] = []
    /// Any other app the user picked.
    @State private var other: String?
    @State private var isPicking = false
    @State private var isChoosing = false
    /// What the user chose, kept until the sheet has closed so it doesn't cover the celebration.
    @State private var chosen: ((inout Pad) -> Void)?

    private var store: PadStore { controller.store }
    private var pad: Pad? { padID.flatMap { store.library[$0] } }

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            StepTitle("Set up your first app", "Every app can have its own controls. Start with one you use all day.")
            HStack(spacing: 4) {
                ForEach(choices, id: \.app) { choice in
                    AppTile(title: InstalledApp.name(choice.app), note: choice.note, isChosen: app == choice.app) {
                        AppIcon(bundleID: choice.app, size: 44)
                    } action: { choose(choice.app) }
                }
                AppTile(title: other.map(InstalledApp.name) ?? "Another app…", note: other == nil ? "Any app you have" : "Click to change", isChosen: other != nil && app == other) {
                    if let other { AppIcon(bundleID: other, size: 44) } else { Image(systemName: "plus.app").font(.system(size: 34)).foregroundStyle(.secondary) }
                } action: {
                    if let other, app != other { choose(other) } else { isPicking = true }
                }
                .popover(isPresented: $isPicking, arrowEdge: .bottom) {
                    AppPicker(exclude: Set(choices.map(\.app))) { new in
                        isPicking = false
                        other = new
                        choose(new)
                    }
                }
            }
            if let pad, let app { controls(pad, app) }
        }
        .task {
            let browser = InstalledApp.defaultBrowser ?? "com.apple.Safari"
            choices = [(browser, "Your browser")] + InstalledApp.ai().prefix(3).map { ($0, "Your AI") }
            if let app, !choices.contains(where: { $0.app == app }) { other = app }
            if app == nil { choose(browser) }
        }
        .onChange(of: hasEnded) { _, hasEnded in if hasEnded { hasSearched = true } }
        .onChange(of: options != nil) { _, isFound in isChoosing = isFound }
        .sheet(isPresented: $isChoosing) {
            guard let chosen, let padID else { return }
            controller.researcher.apply(padID, chosen)
            onSetUp()
        } content: {
            if let options, let app {
                OptionsSheet(app: InstalledApp.name(app), options: options) { change in
                    chosen = change
                    isChoosing = false
                }
            }
        }
    }

    @ViewBuilder private func controls(_ pad: Pad, _ app: String) -> some View {
        if controller.researcher.jobs[pad.id] == nil {
            Button { controller.researcher.start(pad, app: app, from: .web) } label: {
                HStack(spacing: 7) {
                    if PadResearch.Source.web.usesAI { AISymbol() }
                    Text("Find the best controls for \(InstalledApp.name(app))")
                }
            }
            .buttonStyle(AIButtonStyle())
        } else {
            ResearchBar(researcher: controller.researcher, pad: pad) { isChoosing = true }
        }
        TrackpadDrawing(controller: controller, pad: pad)
            .aiRim(isWorking(pad), cornerRadius: 14)
            .frame(maxWidth: 480)
            .frame(maxWidth: .infinity)
        Text("You can change every control later in Rim's window.").foregroundStyle(.secondary)
    }

    private var options: ControlOptions? {
        if let padID, case .found(let options) = controller.researcher.jobs[padID] { options } else { nil }
    }

    private var hasEnded: Bool {
        switch padID.flatMap({ controller.researcher.jobs[$0] }) {
        case .found, .applied, .failed: true
        case .working, nil: false
        }
    }

    private func isWorking(_ pad: Pad) -> Bool {
        if case .working(let source) = controller.researcher.jobs[pad.id] { source.usesAI } else { false }
    }

    private func choose(_ new: String) {
        guard new != app else { return }
        dropUnused()
        app = new
        hasSearched = false
        var id = store.library.pad(for: new).id
        if id == store.library.everyday.id { store.update { id = $0.addPad(for: new, name: InstalledApp.name(new)) } }
        padID = id
    }

    /// Someone who tries a few apps shouldn't end up with pads that do nothing new.
    private func dropUnused() {
        guard let pad else { return }
        if case .applied = controller.researcher.jobs[pad.id] { return }
        controller.researcher.dismiss(pad.id)
        let everyday = store.library.everyday
        guard !PadLibrary.standard.pads.contains(where: { $0.id == pad.id }),
              (pad.left, pad.right, pad.bottom) == (everyday.left, everyday.right, everyday.bottom), pad.buttons == everyday.buttons else { return }
        store.update { $0.pads.removeAll { $0.id == pad.id } }
    }
}

/// The first app is ready. There's nothing to do here but enjoy it and go on.
private struct FirstAppDone: View {
    let controller: Controller
    let pad: Pad
    let app: String

    var body: some View {
        VStack(spacing: 26) {
            VStack(spacing: 6) {
                Text("You did it!").font(.system(size: 44, weight: .bold))
                Text("\(app) now has its own controls.").font(.title3).foregroundStyle(.secondary)
            }
            TrackpadDrawing(controller: controller, pad: pad)
                .allowsHitTesting(false)
                .frame(maxWidth: 480)
                .background { Celebration() }
            Text("You can add more apps later, in Rim's window.").font(.title3).foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
    }
}

/// What connecting an AI is good for, shown as one question and its result, and then how to do it.
private struct AgentStep: View {
    let controller: Controller
    let firstApp: String?

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            StepTitle("The AI connector", """
                \(firstApp.map { "You just set up \($0)." } ?? "You just set up one app.") The AI you already use can do the rest. It can control all of Rim: every app's controls, your shapes and Rim's settings.
                """)
            example
            Divider()
            VStack(alignment: .leading, spacing: 10) {
                Text("Which AI do you use?").font(.title3.weight(.semibold))
                AIConnector(controller: controller)
            }
        }
    }

    private var example: some View {
        HStack(spacing: 14) {
            VStack(alignment: .leading, spacing: 6) {
                Text("You ask").font(.callout).foregroundStyle(.secondary)
                Text("“Set up Rim for Spotify. I skip songs a lot and like the good ones.”")
                    .font(.title3)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .frame(width: 170, alignment: .leading)
            Image(systemName: "arrow.right").font(.title2).foregroundStyle(.secondary).accessibilityLabel("becomes")
            LogoOrbit {
                TrackpadDrawing(controller: controller, pad: .example, isCompact: true)
                    .allowsHitTesting(false)
                    .overlay { Text("Spotify").font(.title3.weight(.medium)).foregroundStyle(.secondary) }
            }
            // Leaves room for the button and what comes after it, also in a small window.
            .frame(width: 380, height: 266)
            .scaleEffect(0.78)
            .frame(width: 296, height: 208)
        }
    }
}

private extension Pad {
    /// Only a picture of what an AI could make. It's never saved.
    static let example: Pad = {
        func command(_ title: String, _ symbol: String) -> Command { Command(title, symbol, .keys([])) }
        var pad = Pad.everyday
        pad.left = .steps(StepControl("Playlists", back: command("Next", "chevron.down"), forward: command("Previous", "chevron.up"), spacing: 7))
        pad.right = .steps(StepControl("Volume", back: command("Quieter", "speaker.wave.1"), forward: command("Louder", "speaker.wave.3"), spacing: 7))
        pad.bottom = .steps(StepControl("Songs", back: command("Previous", "backward.end"), forward: command("Next", "forward.end"), spacing: 7))
        pad.buttons = [command("Like", "heart"), command("Shuffle", "shuffle"), command("Repeat", "repeat"), command("Search", "magnifyingglass")]
        return pad
    }()
}
