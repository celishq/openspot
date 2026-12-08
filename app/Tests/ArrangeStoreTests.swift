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

    func testSettingsOpensInManageOverArrange() async throws {
        _ = model.openSettings()

        XCTAssertEqual(model.arranging, .full)
        XCTAssertEqual(model.manage.place, .openspot)
    }

    func testAClickOnACardInArrangeOpensItsRowInManage() async throws {
        try await arrange()
        XCTAssertTrue(model.visible.contains { $0.id == "alpha" })

        model.tap("alpha")

        XCTAssertEqual(model.manage.place, .all)
        XCTAssertEqual(model.manage.picked, "alpha")
        XCTAssertEqual(model.manage.tab, .settings)
        XCTAssertEqual(model.arranging, .full)
    }

    func testDiscoverListsTheSpotsOfTheStore() async throws {
        try await arrange()

        try await wait("Discover lists the store", until: { Set(model.manage.items(of: .discover).map(\.id)) == ["clock", "paste"] })
        XCTAssertEqual(model.manage.items(of: .discover).first { $0.id == "clock" }?.line, "Tells the time")
    }

    func testAStoreSpotOpensItsAboutPageAndGetPutsItFirstOnThePanel() async throws {
        try await arrange()
        try await wait("Discover lists the store", until: { !model.manage.items(of: .discover).isEmpty })

        model.openStorePage("clock")

        XCTAssertEqual(model.manage.place, .discover)
        XCTAssertEqual(model.manage.picked, "clock")
        try await wait("the page of clock", until: { model.arrangeStore?.page?.id == "clock" })
        model.getPicked()
        try await wait("clock lands first on the panel", until: {
            model.visible.firstIndex { $0.id == "clock" }.map { model.placements[$0].cell } == PanelCell(row: 0, column: 0)
        })
    }

    func testShowStoreOpensTheSpotInDiscover() async throws {
        try await arrange()

        let opened = await model.showStore("clock", search: nil)

        XCTAssertTrue(opened)
        XCTAssertEqual(model.manage.place, .discover)
        XCTAssertEqual(model.manage.picked, "clock")
    }

    func testTheTabsOfYourSpotsPageSwitchBetweenSettingsAndAbout() async throws {
        try await arrange()

        model.openPage(ofSpot: "alpha")
        model.show(tab: .about)

        XCTAssertEqual(model.manage.tab, .about)
        model.show(tab: .settings)
        XCTAssertEqual(model.manage.tab, .settings)
        XCTAssertEqual(model.settingsBook.page, .spotOf("alpha"))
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
        XCTAssertEqual(model.manage.picked, "alpha")
    }
}
