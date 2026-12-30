import Testing
@testable import RimCore

struct AppVersionTests {
    @Test(arguments: [("0.5", "0.6"), ("0.9", "0.10"), ("0.5", "0.5.1"), ("0.9.9", "1.0")])
    func newerVersionsAreGreater(old: String, new: String) throws {
        #expect(try #require(AppVersion(old)) < #require(AppVersion(new)))
    }

    @Test func missingNumbersAreZero() throws {
        #expect(try #require(AppVersion("1")) == #require(AppVersion("1.0.0")))
    }

    @Test(arguments: ["", "0.", "v1", "1.0 beta", "-1", "1.2.3.4.5"])
    func otherTextIsNoVersion(text: String) {
        #expect(AppVersion(text) == nil)
    }
}
