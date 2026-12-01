import XCTest
@testable import OpenspotCore

@MainActor
final class ShippedChipRowsTests: AttachmentCase {
    private var repo: URL {
        Repo.root
    }

    private func rows(of words: String, in paths: [String] = ["spots/links.spot", "spots/snippets.spot", "spots/snooze.spot"]) async throws -> [String] {
        for path in paths {
            let copy = spots.appendingPathComponent(URL(fileURLWithPath: path).lastPathComponent)
            try FileManager.default.copyItem(at: repo.appendingPathComponent(path), to: copy)
            for name in try FileManager.default.contentsOfDirectory(atPath: copy.path) {
                try FileManager.default.setAttributes([.creationDate: Date(timeIntervalSince1970: 1_700_000_000)], ofItemAtPath: copy.appendingPathComponent(name).path)
            }
        }
        try source(adds: words)
        await open()
        try await wait("the value of the chip") { self.chips.first?.value != nil }
        XCTAssertTrue(model.handleKey(ActionKey(name: "tab")))
        return actions
    }

    func testALinkChipOffersTheVerbsOfLinksAndSnooze() async throws {
        let shown = try await rows(of: "url=https://example.com/a title=A app=com.apple.Safari")

        XCTAssertEqual(shown, ["Add to Links", "Snooze…", "Snooze for an hour", "Settings"])
    }

    func testALinkChipOffersAddWish() async throws {
        let shown = try await rows(of: "url=https://shop.example/p/1 title=Lamp app=com.apple.Safari", in: ["store/wishes.spot"])

        XCTAssertEqual(shown, ["Add Wish", "Settings"])
    }

    func testATextChipOffersNoWish() async throws {
        let shown = try await rows(of: "text=Dear\\ Ann title=Selected", in: ["store/wishes.spot", "spots/snooze.spot"])

        XCTAssertEqual(shown, ["Snooze…", "Snooze for an hour", "Settings"])
    }

    func testATextChipOffersSaveAsASnippetAndSnooze() async throws {
        let shown = try await rows(of: "text=Dear\\ Ann title=Selected")

        XCTAssertEqual(shown, ["Save as a snippet", "Snooze…", "Snooze for an hour", "Settings"])
    }
}
