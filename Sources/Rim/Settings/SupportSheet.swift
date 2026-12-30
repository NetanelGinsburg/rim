import SwiftUI

/// Appears when someone opens Rim's window after three months of having it, then every six months, until they say not to.
struct SupportSheet: View {
    let onNever: () -> Void
    let onClose: () -> Void
    @Environment(\.openURL) private var openURL

    /// Copied into the app when it's built.
    private static let photo = Bundle.main.url(forResource: "netanel", withExtension: "jpg").flatMap(NSImage.init(contentsOf:))

    var body: some View {
        VStack(alignment: .leading, spacing: 18) {
            HStack(spacing: 16) {
                if let photo = Self.photo {
                    Image(nsImage: photo).resizable().scaledToFill()
                        .frame(width: 84, height: 84)
                        .clipShape(.circle)
                        .accessibilityLabel("Netanel")
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("Hi, I'm Netanel").font(.title.weight(.semibold))
                    Text("I made Rim").foregroundStyle(.secondary)
                }
            }
            VStack(alignment: .leading, spacing: 10) {
                Text("I'm a young entrepreneur, and I'm building Rim to develop my skills. There's no big company behind it, just me.")
                Text("Rim is free. If it makes your day a little easier, your support helps me keep improving it and learn to build whatever comes next. Even a small amount means a lot to me.")
                Text("Thank you for using something I made.")
            }
            .lineSpacing(2)
            .fixedSize(horizontal: false, vertical: true)
            VStack(spacing: 14) {
                Button {
                    openURL(AboutRim.coffee)
                    onClose()
                } label: {
                    Label("Buy me a coffee", systemImage: "cup.and.saucer.fill")
                        .font(.system(size: 16, weight: .semibold))
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 8)
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.extraLarge)
                .keyboardShortcut(.defaultAction)
                HStack {
                    Button("Don't ask again", action: onNever).buttonStyle(.plain).foregroundStyle(.secondary)
                    Spacer()
                    Button("Not now", action: onClose).keyboardShortcut(.cancelAction)
                }
            }
            .padding(.top, 4)
        }
        .font(.system(size: 14))
        .padding(28)
        .frame(width: 440)
    }
}
