import XCTest
@testable import OpenspotCore

@MainActor
final class ShippedChipRowsTests: AttachmentCase {
    private func rows(of words: String, in names: [String] = ["links", "snippets", "reminders"]) async throws -> [String] {
        for name in names {
            let copy = spots.appendingPathComponent("\(name).spot")
            try FileManager.default.copyItem(at: Repo.spot(name), to: copy)
            for file in try FileManager.default.contentsOfDirectory(atPath: copy.path) {
                try FileManager.default.setAttributes([.creationDate: Date(timeIntervalSince1970: 1_700_000_000)], ofItemAtPath: copy.appendingPathComponent(file).path)
            }
        }
        try source(adds: words)
        await openPanel()
        try await wait("the value of the chip") { self.chips.first?.value != nil }
        XCTAssertTrue(model.handleKey(ActionKey(name: "tab")))
        return actions
    }

    func testALinkChipOffersTheVerbsOfLinksAndReminders() async throws {
        let shown = try await rows(of: "url=https://example.com/a title=A app=com.apple.Safari")

        XCTAssertEqual(shown, ["Add to Links", "Remind Me…", "Remind Me in an Hour", "Settings"])
    }

    func testALinkChipOffersAddWish() async throws {
        let shown = try await rows(of: "url=https://shop.example/p/1 title=Lamp app=com.apple.Safari", in: ["wishes"])

        XCTAssertEqual(shown, ["Add Wish", "Settings"])
    }

    func testATextChipOffersNoWish() async throws {
        let shown = try await rows(of: "text=Dear\\ Ann title=Selected", in: ["wishes", "reminders"])

        XCTAssertEqual(shown, ["Remind Me…", "Remind Me in an Hour", "Settings"])
    }

    func testATextChipOffersSaveAsASnippetAndReminders() async throws {
        let shown = try await rows(of: "text=Dear\\ Ann title=Selected")

        XCTAssertEqual(shown, ["Remind Me…", "Remind Me in an Hour", "Save as a snippet", "Settings"])
    }
}
