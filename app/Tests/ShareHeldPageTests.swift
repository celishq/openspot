import XCTest
@testable import OpenspotCore

@MainActor
final class ShareHeldPageTests: PanelCase {
    override var answerPause: TimeInterval {
        60
    }

    func testShareAsksToSignOnlyOnceItsPageShows() async throws {
        _ = try model.files.account.keyMadeOnce(handle: "kolom")
        let page = FakeMode()
        model.runs.standIn = { [unowned self] spot in
            spot.id == SharedSpot.id ? page : model.runs.mode(of: spot).init(runs: model.runs)
        }
        try script("hello", toml: "title = 'Hello'", "printf 'item=hello\\ntitle=Hello\\n'")
        await openPanel()

        model.share(try XCTUnwrap(model.entries.first { $0.id == "hello" && $0.item == nil }))
        try await wait("the page at its hold, or an ask") { self.model.runs.opening.waitingStarts == 1 || !self.host.asked.isEmpty }
        XCTAssertEqual(host.asked, [])
        await page.frame("text=body\nvalue=The file\n", of: try XCTUnwrap(page.sent.first))

        try await wait("the shared file") { self.model.sharedSpot?.isReady == true }
        defer { if let file = model.sharedSpot?.file { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) } }
        XCTAssertEqual(host.sheetsDuringAsks, [SharedSpot.id])
    }
}
