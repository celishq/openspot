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

    func testArrangeOpensManageAtInstalledWithTheFirstRowPicked() async throws {
        try await arrange()

        XCTAssertEqual(manage.place, .installed)
        XCTAssertEqual(Array(ids(of: .installed).prefix(2)), ["alpha", "beta"])
        XCTAssertEqual(manage.picked, "alpha")
        XCTAssertEqual(model.settingsBook.page, .spotOf("alpha"))
        XCTAssertFalse(manage.isEmpty)
    }

    func testTheAccountAndOpenspotsSettingsArePinnedAboveEveryGroupAndFilter() async throws {
        try await arrange()

        XCTAssertEqual(Array(manage.items.map(\.id).prefix(3)), ["account", "openspot:settings", "alpha"])
        XCTAssertFalse(ids(of: .installed).contains("account"))
        model.show(grouping: .location)
        XCTAssertEqual(manage.groups.first?.items.map(\.id), ["account", "openspot:settings"])
        model.open(place: .store)
        XCTAssertEqual(manage.items.map(\.id), ["account", "openspot:settings"])
        XCTAssertTrue(manage.isEmpty)
    }

    func testOpenspotsSettingsIsOneRowWhoseDetailsSwitchItsSections() async throws {
        try await arrange()

        model.pick("openspot:settings")

        XCTAssertEqual(model.settingsBook.page, .general)
        XCTAssertEqual(model.settingsSection, .general)
        model.showSettings(.keyboard)
        XCTAssertEqual(model.settingsBook.page, .top(.keyboard))
        XCTAssertEqual(model.settingsSection, .keyboard)
        XCTAssertEqual(manage.picked, "openspot:settings")
    }

    func testASmartPlaceShowsOnlyWhenItHoldsASpot() async throws {
        try await arrange()

        XCTAssertEqual(manage.places, [.installed, .store])
    }

    func testAClickPicksARowAndItsPageAndAPointerNeverDoes() async throws {
        try await arrange()

        model.pick("beta")

        XCTAssertEqual(manage.picked, "beta")
        XCTAssertEqual(manage.pickedItem?.title, "Beta")
        XCTAssertEqual(model.settingsBook.page, .spotOf("beta"))
        model.show(tab: .store)
        XCTAssertEqual(manage.tab, .store)
        model.pick("alpha")
        XCTAssertEqual(manage.tab, .settings)
    }

    func testTheAccountIsARowOfInstalled() async throws {
        try await arrange()

        model.openAccount()

        XCTAssertEqual(manage.place, .installed)
        XCTAssertEqual(manage.picked, "account")
        XCTAssertEqual(model.settingsBook.page, .account)
    }

    func testCommandCommaSelectsGeneralUnderInstalled() async throws {
        await model.reload()

        XCTAssertTrue(model.openSettings())

        XCTAssertEqual(model.arranging, .full)
        XCTAssertEqual(manage.place, .installed)
        XCTAssertEqual(manage.picked, "openspot:settings")
        XCTAssertEqual(model.settingsBook.page, .general)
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
        XCTAssertEqual(manage.place, .installed)
        XCTAssertEqual(manage.picked, "beta")
        XCTAssertEqual(manage.tab, .settings)
        XCTAssertEqual(model.settingsBook.page, .spotOf("beta"))
    }

    func testRemoveFromPanelMovesTheRowOffThePanelAndAddToPanelBringsItBack() async throws {
        try await arrange()
        model.pick("beta")
        XCTAssertEqual(manage.pickedItem?.isOnPanel, true)

        model.removePickedFromPanel()

        XCTAssertEqual(manage.pickedItem?.isOffPanel, true)
        XCTAssertFalse(model.visible.contains { $0.id == "beta" })
        model.addPickedToPanel()
        XCTAssertEqual(manage.pickedItem?.isOnPanel, true)
        XCTAssertTrue(model.visible.contains { $0.id == "beta" })
    }

    func testManageForgetsItsPlaceWhenArrangeEnds() async throws {
        try await arrange()
        model.open(place: .store)

        model.endArranging(moving: false)

        XCTAssertFalse(model.settingsBook.isOpen)
        model.arrange()
        XCTAssertEqual(manage.place, .installed)
    }
}
