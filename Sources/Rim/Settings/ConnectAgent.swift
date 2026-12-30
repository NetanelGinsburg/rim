import RimCore
import SwiftUI

/// The AI connector in the settings.
struct ConnectAgent: View {
    let controller: Controller

    var body: some View {
        @Bindable var preferences = controller.preferences
        VStack(alignment: .leading, spacing: 12) {
            SettingLabel("AI connector", "Choose your AI. Once it's connected, just ask it to set up Rim.")
            AIConnector(controller: controller)
        }
        .padding(.vertical, 6)
        Toggle(isOn: $preferences.allowsAgents) {
            SettingLabel("Let connected AIs change Rim", "Your controls, shapes and settings")
        }
    }
}

/// Choose your AI, press one button, connected.
struct AIConnector: View {
    let controller: Controller
    @State var chosen = ChatAI.all[0]
    @State private var hasCopied = false
    @State private var failure: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var isConnected: Bool { controller.agents.clients.contains(where: chosen.isClient) }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 4) {
                ForEach(ChatAI.all + [.other]) { ai in
                    AppTile(title: ai.name, isChosen: chosen == ai) { logo(ai) } action: {
                        chosen = ai
                        hasCopied = false
                        failure = nil
                    }
                }
            }
            Group {
                if isConnected { connected } else { connect }
            }
            .transition(.opacity)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.2), value: isConnected)
            if let trouble {
                Label(trouble, systemImage: "exclamationmark.triangle").fixedSize(horizontal: false, vertical: true)
            }
        }
    }

    private var connect: some View {
        VStack(alignment: .leading, spacing: 8) {
            Button(action: press) {
                Text(buttonTitle).font(.title3.weight(.medium)).padding(.horizontal, 10).padding(.vertical, 4)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
            Text(next).font(.title3).fixedSize(horizontal: false, vertical: true)
            if chosen.app != nil {
                Text("This is for \(chosen.name)'s Mac app. The website can't reach your Mac.").foregroundStyle(.secondary)
            }
        }
    }

    private var connected: some View {
        VStack(alignment: .leading, spacing: 8) {
            Label("\(chosen.name) is connected", systemImage: "checkmark.circle.fill")
                .symbolRenderingMode(.multicolor)
                .font(.title3.weight(.semibold))
            Text("Now just ask it: “Set up Rim for Spotify.”").font(.title3).textSelection(.enabled)
        }
    }

    private var buttonTitle: String {
        if chosen.isMissing { return "Get the \(chosen.name) app" }
        return switch chosen.door {
        case .claude, .chatGPT: "Add Rim to \(chosen.name)"
        case .message where hasCopied: "Copied"
        case .message: chosen.app == nil ? "Copy message" : "Copy message and open \(chosen.name)"
        }
    }

    /// The one thing left to do after the button.
    private var next: String {
        if chosen.isMissing { return "Then come back here to connect it." }
        return switch chosen.door {
        case .claude: "Claude opens. Press Install there, and you're done."
        // Only the Codex side of ChatGPT's app can use what runs on this Mac.
        case .chatGPT: "ChatGPT opens. Press Install there, then ask in a Codex chat."
        case .message: chosen.hint
        }
    }

    private var trouble: String? {
        controller.agents.hasFailed ? "Rim couldn't open the connection. Quit Rim and open it again." : failure
    }

    private func logo(_ ai: ChatAI) -> some View {
        Group {
            if let logo = AILogo.all.first(where: { $0.name == ai.name }) {
                logo.image.resizable().frame(width: 30, height: 30)
            } else {
                Image(systemName: "ellipsis.bubble").font(.system(size: 25)).foregroundStyle(.secondary)
            }
        }
    }

    private func press() {
        failure = nil
        if chosen.isMissing, let page = chosen.download {
            NSWorkspace.shared.open(page)
            return
        }
        controller.preferences.allowsAgents = true
        do {
            switch chosen.door {
            case .claude: open(try AgentSetup.claudeExtension())
            case .chatGPT: open(try AgentSetup.chatGPTLink())
            case .message:
                AgentSetup.copy(AgentSetup.message)
                hasCopied = true
                if let app = chosen.installed { NSWorkspace.shared.openApplication(at: app, configuration: NSWorkspace.OpenConfiguration()) }
            }
        } catch {
            failure = "\(chosen.name) couldn't be opened. Try again."
        }
    }

    private func open(_ item: URL) {
        guard let app = chosen.installed else { return }
        let name = chosen.name
        Task {
            do { _ = try await NSWorkspace.shared.open([item], withApplicationAt: app, configuration: NSWorkspace.OpenConfiguration()) }
            catch { failure = "\(name) couldn't be opened. Try again." }
        }
    }
}

/// An app to choose, with its icon above its name.
struct AppTile<Icon: View>: View {
    let title: String
    var note: String?
    let isChosen: Bool
    @ViewBuilder let icon: Icon
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(spacing: 4) {
                icon.frame(width: 44, height: 44)
                Text(title).font(.callout).lineLimit(1)
                if let note { Text(note).font(.caption).foregroundStyle(.secondary) }
            }
            .frame(minWidth: 84)
            .padding(.horizontal, 6)
            .padding(.vertical, 8)
            .background(.primary.opacity(isChosen ? 0.1 : 0), in: .rect(cornerRadius: 10, style: .continuous))
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isChosen ? .isSelected : [])
    }
}
