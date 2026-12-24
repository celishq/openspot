import XCTest
@testable import OpenspotCore

final class NewCardTests: PanelCase {
    private func install(_ name: String, toml: String = "", _ body: String = "") async throws {
        await model.reload()
        try script(name, toml: "title = '\(name.capitalized)'\n\(toml)", body)
        try spots.spotFile(name).deletingLastPathComponent().take(added: Date())
        await model.reload()
        model.showInstalled(name)
    }

    func testAnInstalledSpotIsNew() async throws {
        try await install("fresh")

        XCTAssertEqual(model.newCards, ["fresh"])
    }

    func testASettledPanelMarksNoCardAndKeepsTheStamp() async throws {
        try await install("fresh")
        let seen = defaults.object(forKey: "grid.seen") as? Date

        model.settleNewCards()

        XCTAssertTrue(model.newCards.isEmpty)
        XCTAssertEqual(defaults.object(forKey: "grid.seen") as? Date, seen)
    }

    func testATapClearsTheMark() async throws {
        try await install("fresh")
        XCTAssertEqual(model.newCards, ["fresh"])

        model.tap("fresh")
        await model.reload()

        XCTAssertTrue(model.newCards.isEmpty)
    }

    func testTheMenuOfACardClearsItsMark() async throws {
        try await install("fresh")
        let entry = try XCTUnwrap(model.entries.first { $0.id == "fresh" })

        model.openMenu(on: SpotsModel.Target(entry: entry, item: nil))

        XCTAssertTrue(model.newCards.isEmpty)
    }

    func testAMoveOfACardClearsItsMark() async throws {
        try await install("fresh")
        model.openHub()

        model.dragSpot("fresh", by: CGSize(width: 80, height: 0))

        XCTAssertTrue(model.newCards.isEmpty)
    }

    func testAResizeOfACardClearsItsMark() async throws {
        try await install("fresh", toml: "size = 'wide'", TestSpot.frame)
        model.openHub()

        model.resizeSpot("fresh", by: CGSize(width: -SpotTokens.cell * 2, height: 0))
        model.dropResize()

        XCTAssertTrue(model.newCards.isEmpty)
    }

    func testATouchOfACardOnTheDesktopClearsItsMarkAndKeepsItCleared() async throws {
        try await install("fresh")
        try await install("other")
        let seen = defaults.object(forKey: "grid.seen") as? Date

        model.touchDesktopCard("fresh")
        XCTAssertEqual(model.newCards, ["other"])
        XCTAssertEqual(defaults.object(forKey: "grid.seen") as? Date, seen)

        model.touchDesktopCard("other")
        XCTAssertTrue(model.newCards.isEmpty)
        XCTAssertNotEqual(defaults.object(forKey: "grid.seen") as? Date, seen)
    }

    func testAUseOfOneCardTellsNoReaderOfAnotherCard() async throws {
        try await install("fresh")
        try await install("other")
        let other = try XCTUnwrap(model.entries.first { $0.id == "other" })
        XCTAssertTrue(model.isNew(other))
        nonisolated(unsafe) var changed = false
        withObservationTracking { _ = self.model.isNew(other) } onChange: { changed = true }

        model.setLevel("fresh", to: 0.5)

        XCTAssertEqual(model.newCards, ["other"])
        XCTAssertFalse(changed)
    }

    func testAHideAfterThePanelShowedClearsTheMark() async throws {
        try await install("fresh", toml: "[actions.go]\ntitle = 'Go'")
        host.show()
        try await wait("the panel") { self.model.isShown }
        XCTAssertEqual(model.mode, .panel)
        XCTAssertEqual(model.newCards, ["fresh"])

        host.dismiss()
        await model.reload()

        XCTAssertTrue(model.newCards.isEmpty)
    }

    func testAHideWithNoNewCardKeepsTheStamp() async throws {
        try script("old", toml: "title = 'Old'", "")
        await model.reload()
        let seen = defaults.object(forKey: "grid.seen") as? Date
        host.show()
        try await wait("the panel") { self.model.isShown && self.model.mode == .panel }

        host.dismiss()

        XCTAssertNotNil(seen)
        XCTAssertEqual(defaults.object(forKey: "grid.seen") as? Date, seen)
    }

    func testAHideAfterAUseMovesTheStamp() async throws {
        try await install("fresh")
        host.show()
        try await wait("the panel") { self.model.isShown && self.model.mode == .panel }
        let seen = defaults.object(forKey: "grid.seen") as? Date
        model.setLevel("fresh", to: 0.5)
        XCTAssertTrue(model.newCards.isEmpty)

        host.dismiss()

        XCTAssertNotEqual(defaults.object(forKey: "grid.seen") as? Date, seen)
    }

    func testAHideWhileASheetCoveredThePanelKeepsTheMark() async throws {
        try await install("list", "printf 'item=a\\ntitle=A\\n'")
        model.open("list")
        try await wait("the open sheet") { self.model.isShown && self.model.openSheetID == "list" }

        host.dismiss()

        XCTAssertEqual(model.newCards, ["list"])
    }

    func testASpotThatWasThereAtTheFirstLoadIsNotNew() async throws {
        try script("old", toml: "title = 'Old'", "")
        try spots.spotFile("old").deletingLastPathComponent().take(added: Date())

        await model.reload()

        XCTAssertTrue(model.newCards.isEmpty)
    }

    func testARunTheAppStartsKeepsTheMark() async throws {
        let heard = folder.appendingPathComponent("heard")
        try await install("setup", toml: "[on]\n\"openspot.spot.install\" = true", "\(TestSpot.event)\necho \"$ev\" >> '\(heard.path)'")
        try await wait("the install run") { (try? String(contentsOf: heard, encoding: .utf8))?.contains("openspot.spot.install") == true }

        XCTAssertEqual(model.newCards, ["setup"])
    }
}
