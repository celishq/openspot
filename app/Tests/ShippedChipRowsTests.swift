import XCTest
@testable import OpenspotCore

@MainActor
final class ShippedChipRowsTests: AttachmentCase {
    private var repo: URL {
        Repo.root
    }

    private func rows(of words: String) async throws -> [String] {
        for path in ["spots/links.spot", "spots/snippets.spot", "spots/snooze.spot"] {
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
        return model.visible.map { "\($0.state.title) · \($0.state.subtitle ?? "")" }
    }

    func testALinkChipOffersTheVerbsOfLinksAndSnooze() async throws {
        let shown = try await rows(of: "url=https://example.com/a title=A app=com.apple.Safari")

        XCTAssertEqual(shown, ["Add to Links · Links", "Snooze… · Snooze", "Snooze for an hour · Snooze"])
    }

    func testATextChipOffersSaveAsASnippetAndSnooze() async throws {
        let shown = try await rows(of: "text=Dear\\ Ann title=Selected")

        XCTAssertEqual(shown, ["Save as a snippet · Snippets", "Snooze… · Snooze", "Snooze for an hour · Snooze"])
    }
}
