import XCTest
@testable import OpenspotCore

@MainActor
final class ViewPlaceTests: PanelCase {
    override func setUp() async throws {
        try await super.setUp()
        for name in ["list", "other"] {
            try TestSpot(toml: "places = ['card']", body: "printf 'text=a\\nvalue=Apple\\n'").write(to: spots.spotFile(name))
        }
        try TestSpot(toml: "places = ['card']", body: "printf 'text=a\\nvalue=Apple\\n'").write(to: spots.spotFile("store"))
        _ = try model.files.config.change { $0.arrangement.set(isWindow: true, of: "store") }
        await model.reload()
    }

    override func openList() async throws {
        model.isShown = true
        model.pushFirst("list", moving: false)
        try await wait("the sheet of the list") { self.model.openSheetID == "list" }
    }

    private func floatList() async throws {
        model.float("list")
        try await wait("the float of the list") { self.host.floats == ["list"] && self.model.runs.floating == ["list"] }
    }

    func testAViewOnACardClosesNoSheetAndNoFloat() async throws {
        try await openList()
        try await floatOther()

        model.close(.card)

        XCTAssertEqual(model.openSheetID, "list")
        XCTAssertEqual(host.landings, [])
        XCTAssertEqual(model.runs.floating, ["other"])
    }

    private func floatOther() async throws {
        model.float("other")
        try await wait("the float of the other spot") { self.model.runs.floating == ["other"] }
    }

    func testAViewInTheOpenSheetOfItsSpotClosesIt() async throws {
        try await openList()

        model.close(.sheet("list"))

        XCTAssertNil(model.openSheetID)
    }

    func testAViewOfOneSpotDoesNotCloseTheOpenSheetOfAnother() async throws {
        try await openList()

        model.close(.sheet("other"))

        XCTAssertEqual(model.openSheetID, "list")
    }

    func testAViewInAFloatLandsItAndLeavesTheOpenSheet() async throws {
        try await openList()
        try await floatOther()

        model.close(.detached("other"))

        XCTAssertEqual(host.landings, ["other"])
        XCTAssertEqual(model.runs.floating, [])
        XCTAssertEqual(model.openSheetID, "list")
    }

    func testAViewInAWindowLandsItAndOneOfALandedSpotLandsNothing() async throws {
        model.openWindow("store")
        try await wait("the window") { self.host.windows == ["store"] && self.model.runs.floating == ["store"] }

        model.close(.detached("list"))
        XCTAssertEqual(host.landings, [])
        model.close(.detached("store"))

        XCTAssertEqual(host.landings, ["store"])
        XCTAssertEqual(model.runs.floating, [])
    }

    func testAViewInASampleClosesNothing() async throws {
        try await openList()
        try await floatOther()

        model.close(.sample)

        XCTAssertEqual(model.openSheetID, "list")
        XCTAssertEqual(host.landings, [])
        XCTAssertEqual(model.runs.floating, ["other"])
    }
}
