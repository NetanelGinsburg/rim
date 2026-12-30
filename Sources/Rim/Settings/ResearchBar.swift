import RimCore
import SwiftUI

/// Where to look.
struct ResearchChooser: View {
    let app: String
    let onPick: (PadResearch.Source) -> Void
    let onConnect: () -> Void
    /// Unknown until Claude Code has answered.
    @State var isSignedIn: Bool?

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            search
            option("Read \(app)'s menus", "Takes a few seconds and stays on this Mac. \(app) has to be open.") { onPick(.menus) }
            if isSignedIn == true {
                option("Ask Claude Code", """
                    More thorough. Takes a few minutes and counts toward your Claude plan. Claude sees the app's name and menu commands.
                    """) { onPick(.claude) }
            }
            option("Connect your own AI…", "Claude, Codex, Cursor or another agent can set up your controls for you.", action: onConnect)
        }
        .padding(16)
        .frame(width: 320, alignment: .leading)
        .task { if isSignedIn == nil, ClaudeCode.url != nil { isSignedIn = await ClaudeCode.isSignedIn() } }
    }

    private var search: some View {
        Group {
            if PadResearch.Source.web.usesAI {
                Button { onPick(.web) } label: {
                    HStack(spacing: 7) {
                        AISymbol()
                        Text("Search with AI")
                    }
                }
                .buttonStyle(AIButtonStyle())
            } else {
                Button("Search the web") { onPick(.web) }
            }
        }
        .help("Searches the web for \(app)'s shortcuts. The search service (Exa or Firecrawl) sees the app's name.")
    }

    private func option(_ title: String, _ detail: String, action: @escaping () -> Void) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Button(title, action: action)
            Text(detail)
                .font(.callout)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }
}

/// How the search is going.
struct ResearchBar: View {
    let researcher: PadResearcher
    let pad: Pad
    let onChoose: () -> Void

    var body: some View {
        switch researcher.jobs[pad.id] {
        case nil: EmptyView()
        case .working(let source):
            bar {
                if source.usesAI { AISymbol(isWorking: true) } else { ProgressView().controlSize(.small) }
                Text(source == .menus ? "Reading the menus…" : "\(source.usesAI ? "Searching with AI" : "Searching the web"). You can keep using your Mac.")
                Spacer()
                Button("Cancel") { researcher.dismiss(pad.id) }
            }
        case .found(let options):
            bar {
                Text("Found \(options.buttons.count) buttons and \(options.slides.count) slides to choose from.")
                Spacer()
                Button("Close") { researcher.dismiss(pad.id) }
                Button("Choose…", action: onChoose)
            }
        case .failed(let message, let source):
            bar {
                Text(message).lineLimit(3)
                Spacer()
                Button("Try again") { researcher.start(pad, from: source) }
                Button("Close") { researcher.dismiss(pad.id) }
            }
        case .applied(let result, _):
            // Once the user changes something else, undoing would throw that away too.
            if pad == result {
                bar {
                    Text("New controls set.")
                    Spacer()
                    Button("Undo") { researcher.undo(pad.id) }
                    Button("Done") { researcher.dismiss(pad.id) }
                }
            }
        }
    }

    private func bar(@ViewBuilder _ content: () -> some View) -> some View {
        HStack(spacing: 10, content: content)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(.primary.opacity(0.06), in: .rect(cornerRadius: 8))
    }
}
