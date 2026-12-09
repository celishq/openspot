import XCTest
@testable import OpenspotCore

@MainActor
final class ManageTabTests: PanelCase {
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
        await model.reload()
        model.arrange()
        try await wait("Discover lists the store", until: { manage.store.count == 2 })
    }

    func testEachTabKeepsItsPickScrollAndFoldsAcrossASwitchAndAReopen() async throws {
        try await arrange()
        model.pick("beta")
        manage.keep(listOffset: 80)

        model.show(tab: .store)

        XCTAssertEqual(manage.tab, .store)
        XCTAssertEqual(manage.listStart, .top)
        XCTAssertTrue(manage.items.allSatisfy { if case .store = $0.kind { true } else { false } })
        model.pick("paste")
        manage.keep(listOffset: 40)
        model.show(tab: .library)
        XCTAssertEqual(manage.picked, "beta")
        XCTAssertEqual(manage.listStart, .offset(80))
        model.show(tab: .store)
        XCTAssertEqual(manage.picked, "paste")
        XCTAssertEqual(manage.listStart, .offset(40))
        model.endArranging(moving: false)
        model.arrange()
        XCTAssertEqual(manage.tab, .store)
        XCTAssertEqual(manage.picked, "paste")
        XCTAssertEqual(manage.listStart, .offset(40))
    }

    func testBackReturnsToTheTabYouLeftAndAStorePageOpensInTheStoreTab() async throws {
        try await arrange()
        model.pick("beta")

        model.show(tab: .store)
        model.goBack()

        XCTAssertEqual(manage.tab, .library)
        XCTAssertEqual(manage.picked, "beta")
        model.openStorePage("clock")
        XCTAssertEqual(manage.tab, .store)
        XCTAssertEqual(manage.picked, "clock")
        model.openPage(ofSpot: "alpha")
        XCTAssertEqual(manage.tab, .library)
    }

    func testTheLibraryListsOpenspotsSettingsUnfoldedFirstThenYourSpotsAndASettingsPageUnfoldsThem() async throws {
        try await arrange()

        XCTAssertEqual(manage.groups.map(\.title), ["Openspot", "On the Panel"])
        XCTAssertEqual(manage.groups.first?.isFolded, false)
        XCTAssertEqual(manage.groups.first?.items.first?.id, "account")
        XCTAssertFalse(manage.items.contains { if case .store = $0.kind { true } else { false } })
        XCTAssertEqual(manage.picked, "alpha")
        model.fold("pinned")
        XCTAssertEqual(manage.groups.first?.isFolded, true)
        XCTAssertTrue(model.openSettings())
        XCTAssertEqual(manage.picked, "openspot:general")
        XCTAssertEqual(manage.groups.first?.isFolded, false)
    }

    func testImportAddsAFolderOfSpotsToTheStoreTab() async throws {
        try await arrange()
        let extra = folder.appendingPathComponent("extra", isDirectory: true)
        try "#!/bin/sh\necho one\n".writeScript(to: extra.appendingPathComponent("zone.spot/zone.sh"), toml: "title = 'Zone'")

        model.importSpots(from: extra)

        try await wait("the store lists zone", until: { manage.store.contains { $0.id == "zone" } })
    }

    func testASearchEndsWithTheCountOfMatchesInTheOtherTabWhichSwitchesWithTheSameQuery() async throws {
        try await arrange()

        model.searchManage("a")

        XCTAssertEqual(manage.elsewhere, ManageElsewhere(tab: .store, count: 1))
        XCTAssertEqual(manage.elsewhere?.title, "1 Result in the Store")
        model.show(tab: .store)
        XCTAssertEqual(manage.query, "a")
        XCTAssertEqual(manage.items.map(\.id), ["paste"])
        XCTAssertEqual(manage.elsewhere?.tab, .library)
        XCTAssertEqual(manage.elsewhere?.title.hasSuffix("in Your Library"), true)
        model.searchManage("")
        XCTAssertNil(manage.elsewhere)
    }

    func testTheTabSwitchAndTheViewMenuLeaveTheToolbarWithTheListColumn() async throws {
        try await arrange()
        XCTAssertTrue(manage.isListShown)

        model.showList(false)

        XCTAssertFalse(manage.isListShown)
        model.showList(true)
        XCTAssertTrue(manage.isListShown)
    }
}
