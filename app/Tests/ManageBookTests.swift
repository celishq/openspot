import XCTest
@testable import OpenspotCore

@MainActor
final class ManageBookTests: PanelCase {
    private var manage: ManageBook {
        model.manage
    }

    private func ids(of place: ManagePlace) -> [String] {
        manage.items(of: place).map(\.id)
    }

    private func arrange() async throws {
        try script("alpha", toml: "title = 'Alpha'", "")
        try script("beta", toml: "title = 'Beta'", "")
        await model.reload()
        model.arrange()
    }

    func testArrangeOpensManageAtYourSpotsWithTheFirstRowPicked() async throws {
        try await arrange()

        XCTAssertEqual(manage.place, .all)
        XCTAssertEqual(Array(ids(of: .all).prefix(2)), ["alpha", "beta"])
        XCTAssertEqual(manage.picked, "alpha")
        XCTAssertEqual(model.settingsBook.page, .spotOf("alpha"))
    }

    func testTheOpenspotPlaceListsTheSettingsPagesAndOpensAtTheFirst() async throws {
        try await arrange()

        model.open(place: .openspot)

        XCTAssertEqual(ids(of: .openspot), ["general", "keyboard", "look", "access", "context-menu"])
        XCTAssertEqual(manage.picked, "general")
        XCTAssertEqual(model.settingsBook.page, .general)
    }

    func testAPlaceThatWaitsForNothingIsNotListed() async throws {
        try await arrange()

        XCTAssertEqual(manage.places, [.openspot, .all, .offPanel, .running, .discover])
    }

    func testAClickPicksARowAndItsPageAndAPointerNeverDoes() async throws {
        try await arrange()

        model.pick("beta")

        XCTAssertEqual(manage.picked, "beta")
        XCTAssertEqual(manage.pickedItem?.title, "Beta")
        XCTAssertEqual(model.settingsBook.page, .spotOf("beta"))
        model.show(tab: .about)
        XCTAssertEqual(manage.tab, .about)
        model.pick("alpha")
        XCTAssertEqual(manage.tab, .settings)
    }

    func testTheAccountOpensItsPageWithNoRow() async throws {
        try await arrange()

        model.open(place: .account)

        XCTAssertNil(manage.picked)
        XCTAssertEqual(model.settingsBook.page, .account)
    }

    func testCommandCommaOpensManageAtTheFirstPageOfOpenspot() async throws {
        await model.reload()

        XCTAssertTrue(model.openSettings())

        XCTAssertEqual(model.arranging, .full)
        XCTAssertEqual(manage.place, .openspot)
        XCTAssertEqual(manage.picked, "general")
    }

    func testCommandCommaOnACardOpensManageAtItsRowAtSettings() async throws {
        try script("alpha", toml: "title = 'Alpha'", "printf 'item=a\\ntitle=A\\n'")
        try script("beta", toml: "title = 'Beta'", "printf 'item=b\\ntitle=B\\n'")
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        model.selected = try XCTUnwrap(model.visible.firstIndex { $0.id == "beta" })

        XCTAssertTrue(model.handleKey(ActionKey(name: ",", isCommand: true)))

        XCTAssertEqual(model.arranging, .full)
        XCTAssertEqual(manage.place, .all)
        XCTAssertEqual(manage.picked, "beta")
        XCTAssertEqual(manage.tab, .settings)
        XCTAssertEqual(model.settingsBook.page, .spotOf("beta"))
    }

    func testRemoveFromPanelMovesTheRowOffThePanelAndAddToPanelBringsItBack() async throws {
        try await arrange()
        model.pick("beta")
        XCTAssertEqual(manage.pickedItem?.isOnPanel, true)

        model.removePickedFromPanel()

        XCTAssertEqual(ids(of: .offPanel), ["beta"])
        XCTAssertEqual(manage.pickedItem?.isOffPanel, true)
        XCTAssertFalse(model.visible.contains { $0.id == "beta" })
        model.addPickedToPanel()
        XCTAssertEqual(ids(of: .offPanel), [])
        XCTAssertTrue(model.visible.contains { $0.id == "beta" })
    }

    func testManageForgetsItsPlaceWhenArrangeEnds() async throws {
        try await arrange()
        model.open(place: .openspot)

        model.endArranging(moving: false)

        XCTAssertFalse(model.settingsBook.isOpen)
        model.arrange()
        XCTAssertEqual(manage.place, .all)
    }
}
