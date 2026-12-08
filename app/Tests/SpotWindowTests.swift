import XCTest
@testable import OpenspotCore

@MainActor
final class SpotWindowTests: PanelCase {
    override func setUp() async throws {
        try await super.setUp()
        takeCalls()
    }

    private func windowSpot() async throws {
        try TestSpot(toml: "title = 'Board'\nplaces = ['card']", body: "printf 'item=a\\ntitle=Apple\\n'").write(to: spots.spotFile("board"))
        _ = try model.files.config.change { $0.arrangement.set(isWindow: true, of: "board") }
        await model.reload()
    }

    func testASecondOpenBringsTheSameWindowToTheFront() async throws {
        try await windowSpot()
        model.isShown = true

        XCTAssertTrue(model.open("board"))
        try await wait("the window") { self.host.windows == ["board"] }
        XCTAssertTrue(model.open("board"))
        try await wait("the window again") { self.host.windows == ["board", "board"] }

        XCTAssertEqual(model.runs.floating, ["board"])
        XCTAssertEqual(host.landings, [])
        XCTAssertFalse(model.isShown)
    }
}
