import XCTest
@testable import OpenspotCore

@MainActor
final class ShippedChipRowsTests: AttachmentCase {
    private let shipped = ["links", "snippets", "reminders"]

    override var defaultConfig: URL? {
        Repo.root.appendingPathComponent("app/defaults.toml")
    }

    func testALinkChipOffersTheVerbsOfLinksAndReminders() async throws {
        let shown = try await rows(of: "url=https://example.com/a title=A app=com.apple.Safari", in: shipped)

        XCTAssertEqual(shown, ["Add to Links", "Remind Me…", "Remind Me in an Hour", "Settings"])
    }

    func testATextChipOffersRemindersAndASnippetAboveTheGapsItCanFill() async throws {
        let shown = try await rows(of: "text=Dear\\ Ann title=Selected", in: shipped)

        XCTAssertEqual(shown, ["Remind Me…", "Remind Me in an Hour", "Save as a snippet", "Open with a Link…", "Fill a Snippet…", "Settings"])
    }
}
