import Testing
@testable import RimCore

private let apps = ["BambuStudio", "Calculator", "Claude", "Claude Duet", "Google Chrome", "Notes", "Spotify", "Visual Studio Code", "WhatsApp"]
    .map { Command($0, "app", .openApp(bundleID: $0)) }
private func found(_ wish: String) -> [String] { WishMatch.apps(in: wish, among: apps).map(\.title) }

@Test func `asking for an app finds it first`() {
    for wish in ["open Claude", "Open claude.", "launch the Claude app please", "make a shape that opens Claude", "claude", "תפתח את קלוד", "פתח קלוד"] {
        #expect(found(wish).first == "Claude", "\(wish)")
    }
    #expect(found("open chrome") == ["Google Chrome"])
    #expect(found("open bambu") == ["BambuStudio"])
    #expect(found("open bambu studio") == ["BambuStudio"])
    #expect(found("go to visual studio") == ["Visual Studio Code"])
    #expect(found("תפתח וואטסאפ") == ["WhatsApp"])
    #expect(found("תפתח את ספוטיפיי") == ["Spotify"])
    #expect(found("פתח כרום") == ["Google Chrome"])
}

@Test func `asking for something else finds no app`() {
    for wish in ["open a new chat in Claude", "open", "new tab", "lock my screen", "open settings", "write notes", "תשמור את הקובץ", ""] {
        #expect(found(wish).isEmpty, "\(wish)")
    }
}

@Test func `searching doesn't depend on the order of words`() {
    #expect(WishMatch.fits("screen lock", "Lock screen"))
    #expect(WishMatch.fits("lock my screen", "Lock screen"))
    #expect(WishMatch.fits("shot", "Screenshot"))
    #expect(WishMatch.fits("open settings", "App settings"))
    #expect(!WishMatch.fits("close tab", "Close window"))
    #expect(!WishMatch.fits("the", "Lock screen"))
}
