import XCTest
@testable import OpenspotCore

@MainActor
final class ShippedChipRowsTests: AttachmentCase {
    private let shipped = ["links", "snippets", "reminders"]

    func testALinkChipOffersTheVerbsOfLinksAndReminders() async throws {
        let shown = try await rows(of: "url=https://example.com/a title=A app=com.apple.Safari", in: shipped)

        XCTAssertEqual(shown, ["Add to Links", "Remind Me…", "Remind Me in an Hour", "Settings"])
    }

    func testATextChipOffersSaveAsASnippetAndReminders() async throws {
        let shown = try await rows(of: "text=Dear\\ Ann title=Selected", in: shipped)

        XCTAssertEqual(shown, ["Remind Me…", "Remind Me in an Hour", "Save as a snippet", "Settings"])
    }
}
