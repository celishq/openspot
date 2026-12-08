import XCTest
@testable import OpenspotCore

@MainActor
final class ManageGridTests: PanelCase {
    private var manage: ManageBook {
        model.manage
    }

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

    private func arrange() async throws {
        try script("alpha", toml: "title = 'Alpha'", "")
        try script("beta", toml: "title = 'Beta'", "")
        try script("clockwork", toml: "title = 'Clockwork'\n[settings]\nhands = { type = 'text', title = 'Clock hands' }", "")
        await model.reload()
        model.arrange()
        try await wait("Discover lists the store", until: { manage.items(of: .store).count == 2 })
    }

    func testTheStoreStartsInGridAndEachOtherPlaceInList() async throws {
        try await arrange()

        XCTAssertEqual(manage.layout(of: .store), .grid)
        XCTAssertEqual(manage.layout(of: .installed), .list)
        XCTAssertFalse(manage.isGrid)
        model.open(place: .store)
        XCTAssertTrue(manage.isGrid)
    }

    func testTheSwitchIsKeptPerPlaceUntilTheAppQuits() async throws {
        try await arrange()

        model.show(layout: .grid)
        model.open(place: .running)

        XCTAssertEqual(manage.layout, .list)
        model.endArranging(moving: false)
        model.arrange()
        XCTAssertEqual(manage.place, .installed)
        XCTAssertEqual(manage.layout, .grid)
    }

    func testATileOpensItsPageInPlaceAndBackReturnsToTheGrid() async throws {
        try await arrange()
        model.show(layout: .grid)

        model.openItem("beta")

        XCTAssertEqual(manage.opened, "beta")
        XCTAssertEqual(manage.picked, "beta")
        XCTAssertEqual(model.settingsBook.page, .spotOf("beta"))
        model.closeItem()
        XCTAssertNil(manage.opened)
        XCTAssertTrue(manage.isGrid)
    }

    func testAStoreTileOpensItsAboutPage() async throws {
        try await arrange()
        model.open(place: .store)

        model.openItem("clock")

        XCTAssertEqual(manage.opened, "clock")
        try await wait("the page of clock", until: { model.arrangeStore?.page?.id == "clock" })
    }

    func testASearchFindsYourSpotsTheStoreAndSettingsRowsAndPicksTheFirst() async throws {
        takeCalls()
        try await arrange()
        await model.settingsBook.read()
        model.show(layout: .grid)

        model.searchManage("clock")

        XCTAssertFalse(manage.isGrid)
        XCTAssertEqual(manage.found.yours.map(\.id), ["clockwork"])
        XCTAssertEqual(manage.found.store.map(\.id), ["clock"])
        XCTAssertEqual(manage.found.settings.map(\.id), ["clockwork/hands"])
        XCTAssertEqual(manage.items.map(\.id), ["clockwork", "clock", "clockwork/hands"])
        XCTAssertEqual(manage.picked, "clockwork")
    }

    func testASettingsResultOpensItsPageAndMarksItsRow() async throws {
        takeCalls()
        try await arrange()
        await model.settingsBook.read()
        model.searchManage("hands")

        model.pick("clockwork/hands")

        XCTAssertEqual(model.settingsBook.page, .spotOf("clockwork"))
        XCTAssertEqual(model.settingsBook.target, "clockwork/hands")
    }

    func testEscClearsTheSearchAndStaysInArrange() async throws {
        try await arrange()
        model.searchManage("beta")

        XCTAssertTrue(model.handleKey(escape))

        XCTAssertEqual(manage.query, "")
        XCTAssertEqual(manage.items.map(\.id), manage.items(of: .installed).map(\.id))
        XCTAssertEqual(model.arranging, .full)
    }
}
