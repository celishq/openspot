import XCTest
@testable import OpenspotCore

@MainActor
final class ArrangeStoreTests: PanelCase {
    private var shop: URL {
        folder.appendingPathComponent("store", isDirectory: true)
    }

    override var environment: [String: String] {
        super.environment.merging(["OPENSPOT_STORE": shop.path]) { _, new in new }
    }

    override func setUpFolder() throws {
        try "#!/bin/sh\necho one\n".writeScript(to: shop.appendingPathComponent("clock.spot/clock.sh"), toml: "title = 'Clock'\ndetail = 'Tells the time'")
        try "#!/bin/sh\necho one\n".writeScript(to: shop.appendingPathComponent("paste.spot/paste.sh"), toml: "title = 'Paste'")
    }

    private var listed: [String] {
        model.arrangeStore?.cards.map(\.id) ?? []
    }

    private func arrange() async throws {
        try TestSpot(toml: "title = 'Clockwork'", body: "").write(to: spots.spotFile("clockwork"))
        try TestSpot(toml: "title = 'Notes'", body: "").write(to: spots.spotFile("notes"))
        try script("alpha", toml: "title = 'Alpha'", "")
        await model.reload()
        model.takeOffPanel("clockwork")
        model.takeOffPanel("notes")
        model.shelf.place(screen: CGSize(width: 1440, height: 900), windowOrigin: CGPoint(x: 520, y: 40))
        model.arrange()
    }

    func testArrangeListsTheSpotsOfTheBuiltInStore() async throws {
        try await arrange()

        try await wait("the store lists its spots", until: { Set(listed) == ["clock", "paste"] })
    }

    func testTheFieldFiltersYourSpotsAndTheStoreAlike() async throws {
        try await arrange()
        try await wait("the store lists its spots", until: { listed.count == 2 })

        model.searchShelf("clock")

        XCTAssertEqual(model.shelf.spots.map(\.id), ["clockwork"])
        XCTAssertEqual(listed, ["clock"])
    }

    func testTheStoreGoesWhenArrangeEnds() async throws {
        try await arrange()
        try await wait("the store lists its spots", until: { !listed.isEmpty })

        model.endArranging(moving: false)

        XCTAssertNil(model.arrangeStore)
    }

    func testAStoreSpotInstalledFromItsPageInArrangeLandsFirstOnThePanel() async throws {
        try await arrange()
        let store = try XCTUnwrap(model.arrangeStore)
        try await wait("the store lists its spots", until: { listed.count == 2 })

        await store.open("clock", isModal: true)
        XCTAssertTrue(store.isModal)
        await store.installPage()

        try await wait("clock lands first on the panel", until: {
            model.visible.firstIndex { $0.id == "clock" }.map { model.placements[$0].cell } == PanelCell(row: 0, column: 0)
        })
        XCTAssertFalse(store.isModal)
    }

    func testSettingsOpensAsAPageOverArrange() async throws {
        _ = model.openSettings()

        XCTAssertEqual(model.arranging, .full)
        XCTAssertTrue(model.isSettingsShown)
        model.closeSettings()
        XCTAssertFalse(model.isSettingsShown)
        XCTAssertEqual(model.arranging, .full)
    }

    func testAClickOnACardInArrangeOpensItsPage() async throws {
        try await arrange()
        XCTAssertTrue(model.visible.contains { $0.id == "alpha" })

        model.tap("alpha")

        XCTAssertEqual(model.spotPage, SpotPage(id: "alpha", tab: .settings))
        XCTAssertEqual(model.arranging, .full)
    }

    func testEscClosesThePageOnTopFirstAndThenTheOneUnderIt() async throws {
        try await arrange()
        try await wait("the store lists its spots", until: { listed.count == 2 })
        _ = model.openSettings()
        let opened = await model.showStore("clock", search: nil)
        XCTAssertTrue(opened)

        XCTAssertTrue(model.handleKey(ActionKey(name: "escape")))
        XCTAssertEqual(model.arrangeStore?.isModal, false)
        XCTAssertTrue(model.isSettingsShown)
        XCTAssertTrue(model.handleKey(ActionKey(name: "escape")))
        XCTAssertFalse(model.isSettingsShown)
        XCTAssertEqual(model.arranging, .full)
    }

    func testCommandWClosesEveryPageButKeepsArrange() async throws {
        try await arrange()
        try await wait("the store lists its spots", until: { listed.count == 2 })
        _ = model.openSettings()
        _ = await model.showStore("clock", search: nil)

        XCTAssertTrue(model.handleKey(ActionKey(name: "w", isCommand: true)))

        XCTAssertEqual(model.arrangeStore?.isModal, false)
        XCTAssertFalse(model.isSettingsShown)
        XCTAssertEqual(model.arranging, .full)
    }

    func testTheStoreLaysEachCardAtItsOwnSizeAndASpotWithNoCardAsOneCell() async throws {
        try await arrange()
        let store = try XCTUnwrap(model.arrangeStore)
        try await wait("the store lists its spots", until: { listed.count == 2 })

        store.lay(columns: 4)

        XCTAssertEqual(store.placements.count, store.cards.count)
        for placement in store.placements {
            let card = store.cards[placement.index]
            XCTAssertEqual(placement.size, card.samples.drawsCard ? card.samples.size : .small, card.id)
        }
    }

    func testAStoreCardOpensItsAboutTabAndASpotYouLackHasNoSettingsTab() async throws {
        try await arrange()
        try await wait("the store lists its spots", until: { listed.count == 2 })

        model.openStorePage("clock")
        model.show(tab: .settings)

        XCTAssertEqual(model.spotPage, SpotPage(id: "clock", tab: .about))
        try await wait("the page of clock", until: { model.arrangeStore?.page?.id == "clock" })
        XCTAssertTrue(model.handleKey(ActionKey(name: "escape")))
        XCTAssertNil(model.spotPage)
        XCTAssertEqual(model.arrangeStore?.isModal, false)
    }

    func testTheTabsOfYourSpotsPageSwitchBetweenSettingsAndAbout() async throws {
        try script("alpha", toml: "title = 'Alpha'", "")
        try await arrange()

        model.openPage(ofSpot: "alpha")
        model.show(tab: .about)

        XCTAssertEqual(model.spotPage, SpotPage(id: "alpha", tab: .about))
        model.show(tab: .settings)
        XCTAssertEqual(model.spotPage?.tab, .settings)
    }

    func testArrangeStepsAsideWhileSystemSettingsIsInFrontAndComesBackWithItsPage() async throws {
        try await arrange()
        model.openPage(ofSpot: "alpha")

        model.frontAppChanged(to: SpotsModel.settingsApp)

        XCTAssertEqual(host.asides, [true])
        XCTAssertEqual(host.dismissals, 0)
        model.comeBack()
        XCTAssertEqual(host.asides, [true, false])
        XCTAssertEqual(model.arranging, .full)
        XCTAssertEqual(model.spotPage?.id, "alpha")
    }
}
