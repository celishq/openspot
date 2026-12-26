import XCTest
@testable import OpenspotCore

@MainActor
final class ShareHeldPageTests: PanelCase {
    private final class LateMode: OnceMode {
        private var held: [OpenCall]? = []

        override func send(_ call: OpenCall) -> Bool {
            guard held == nil else { return super.send(call) }
            held?.append(call)
            return true
        }

        func release() {
            let calls = held ?? []
            held = nil
            calls.forEach { _ = send($0) }
        }
    }

    override var answerPause: TimeInterval {
        60
    }

    func testShareAsksToSignOnlyOnceItsPageShows() async throws {
        _ = try model.files.account.keyMadeOnce(handle: "kolom")
        let page = LateMode(runs: model.runs)
        model.runs.standIn = { [unowned self] spot in
            spot.id == SharedSpot.id ? page : model.runs.mode(of: spot).init(runs: model.runs)
        }
        try script("hello", toml: "title = 'Hello'", "printf 'item=hello\\ntitle=Hello\\n'")
        await openPanel()

        model.share(try XCTUnwrap(model.entries.first { $0.id == "hello" && $0.item == nil }))
        try await wait("the page at its hold, or an ask") { self.model.runs.opening.waitingStarts == 1 || !self.host.asked.isEmpty }
        XCTAssertEqual(host.asked, [])
        page.release()

        try await wait("the shared file") { self.model.sharedSpot?.isReady == true }
        defer { if let file = model.sharedSpot?.file { try? FileManager.default.removeItem(at: file.deletingLastPathComponent()) } }
        XCTAssertEqual(host.sheetsDuringAsks, [SharedSpot.id])
    }
}
