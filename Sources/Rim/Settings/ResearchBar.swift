import RimCore
import SwiftUI

/// Where to look, and what each choice costs.
struct ResearchChooser: View {
    let app: String
    let onPick: (PadResearch.Source) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("An AI picks the buttons and slides for \(app). You can undo it, or change anything afterwards.")
                .fixedSize(horizontal: false, vertical: true)
            ForEach(PadResearch.sources, id: \.self) { source in
                VStack(alignment: .leading, spacing: 4) {
                    Button(source.title(app)) { onPick(source) }
                    Text(source.detail(app))
                        .font(.callout)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
        }
        .padding(16)
        .frame(width: 320, alignment: .leading)
    }
}

extension PadResearch.Source {
    fileprivate func title(_ app: String) -> String {
        switch self {
        case .web: "Research on the web"
        case .claude: "Research with Claude Code"
        case .menus: "Choose from \(app)'s menus"
        }
    }

    fileprivate func detail(_ app: String) -> String {
        switch self {
        case .web: """
            Free, no account needed. Takes about half a minute. A search service (Exa or Firecrawl) sees the \
            app's name. The pages are read by an AI on this Mac.
            """
        case .claude: """
            More thorough. Claude looks up how people use \(app). Takes a few minutes and counts toward your Claude plan. Sends the app's \
            name and menu commands to Claude.
            """
        case .menus: "Takes a few seconds and stays on this Mac. \(app) has to be open."
        }
    }
}

/// How the search is going, and what it changed.
struct ResearchBar: View {
    let researcher: PadResearcher
    let pad: Pad
    @State private var isShowingReasons = false

    var body: some View {
        switch researcher.jobs[pad.id] {
        case nil: EmptyView()
        case .working(let source):
            bar {
                ProgressView().controlSize(.small)
                Text(source == .menus ? "Reading the menus…" : "Researching on the web. You can keep using your Mac.")
                Spacer()
                Button("Cancel") { researcher.dismiss(pad.id) }
            }
        case .failed(let message, let source):
            bar {
                Text(message).lineLimit(3)
                Spacer()
                Button("Try again") { researcher.start(pad, from: source) }
                Button("Close") { researcher.dismiss(pad.id) }
            }
        case .done(let result, _, let notes, let source):
            // Once the user changes something, undoing would throw that away too.
            if pad == result {
                bar {
                    Text(summary(notes, source)).lineLimit(3)
                    Spacer()
                    Button("Why these?") { isShowingReasons = true }
                        .popover(isPresented: $isShowingReasons, arrowEdge: .bottom) { ReasonList(notes: notes) }
                    Button("Undo") { researcher.undo(pad.id) }
                    Button("Keep") { researcher.dismiss(pad.id) }
                }
            }
        }
    }

    private func summary(_ notes: [PadProposal.Note], _ source: PadResearch.Source) -> String {
        let unsure = notes.count { !$0.isInMenu }
        if unsure == 0 { return "New controls set. The app's own menus confirm every shortcut." }
        return "New controls set. Try \(unsure == 1 ? "one of them" : "\(unsure) of them") first: the menus don't confirm the shortcut."
    }

    private func bar(@ViewBuilder _ content: () -> some View) -> some View {
        HStack(spacing: 10, content: content)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(.primary.opacity(0.06), in: .rect(cornerRadius: 8))
    }
}

private struct ReasonList: View {
    let notes: [PadProposal.Note]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                ForEach(notes, id: \.self) { note in
                    HStack(alignment: .firstTextBaseline, spacing: 10) {
                        Image(systemName: note.command.symbol).frame(width: 20)
                        VStack(alignment: .leading, spacing: 2) {
                            HStack {
                                Text(note.command.title)
                                Spacer()
                                Text(note.command.action.shortcut ?? "").foregroundStyle(.secondary)
                            }
                            if !note.why.isEmpty { Text(note.why).font(.callout).foregroundStyle(.secondary) }
                            if !note.isInMenu { Text("Not in the menus. Try it once.").font(.callout) }
                        }
                        .fixedSize(horizontal: false, vertical: true)
                    }
                }
            }
            .padding(16)
        }
        .frame(width: 340)
        .frame(maxHeight: 380)
    }
}
