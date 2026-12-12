import XCTest
@testable import OpenspotCore

@MainActor
final class LibraryTabTests: PanelCase {
    private var library: LibraryBook {
        model.library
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
        try await wait("Discover lists the store", until: { library.store.count == 2 })
    }

    func testEachTabKeepsItsPickScrollAndFoldsAcrossASwitchAndAReopenWhichOpensTheLibraryTabUnlessToldOtherwise() async throws {
        try await arrange()
        model.pick("beta")
        library.keep(listOffset: 80)

        model.show(tab: .store)

        XCTAssertEqual(library.tab, .store)
        XCTAssertEqual(library.listStart, .top)
        XCTAssertTrue(library.items.allSatisfy { if case .store = $0.kind { true } else { false } })
        model.pick("paste")
        library.keep(listOffset: 40)
        model.show(tab: .library)
        XCTAssertEqual(library.picked, "beta")
        XCTAssertEqual(library.listStart, .offset(80))
        model.show(tab: .store)
        XCTAssertEqual(library.picked, "paste")
        XCTAssertEqual(library.listStart, .offset(40))
        model.endArranging(moving: false)
        model.arrange()
        XCTAssertEqual(library.tab, .library)
        XCTAssertEqual(library.picked, "beta")
        XCTAssertEqual(library.listStart, .offset(80))
        model.endArranging(moving: false)
        model.arrange(at: .store)
        XCTAssertEqual(library.tab, .store)
        XCTAssertEqual(library.picked, "paste")
        XCTAssertEqual(library.listStart, .offset(40))
    }

    func testBackReturnsToTheTabYouLeftAndAStorePageOpensInTheStoreTab() async throws {
        try await arrange()
        model.pick("beta")

        model.show(tab: .store)
        model.goBack()

        XCTAssertEqual(library.tab, .library)
        XCTAssertEqual(library.picked, "beta")
        model.openStorePage("clock")
        XCTAssertEqual(library.tab, .store)
        XCTAssertEqual(library.picked, "clock")
        model.openPage(ofSpot: "alpha")
        XCTAssertEqual(library.tab, .library)
    }

    func testTheLibraryListsOpenspotsSettingsUnfoldedFirstThenYourSpotsAndASettingsPageUnfoldsThem() async throws {
        try await arrange()

        XCTAssertEqual(library.groups.map(\.title), ["Openspot", "On the Panel"])
        XCTAssertEqual(library.groups.first?.isFolded, false)
        XCTAssertEqual(library.groups.first?.items.first?.id, "account")
        XCTAssertFalse(library.items.contains { if case .store = $0.kind { true } else { false } })
        XCTAssertEqual(library.picked, "alpha")
        model.fold("pinned")
        XCTAssertEqual(library.groups.first?.isFolded, true)
        XCTAssertTrue(model.openSettings())
        XCTAssertEqual(library.picked, "openspot:general")
        XCTAssertEqual(library.groups.first?.isFolded, false)
    }

    func testImportAddsAFolderOfSpotsToTheStoreTab() async throws {
        try await arrange()
        let extra = folder.appendingPathComponent("extra", isDirectory: true)
        try "#!/bin/sh\necho one\n".writeScript(to: extra.appendingPathComponent("zone.spot/zone.sh"), toml: "title = 'Zone'")

        model.importSpots(from: extra)

        try await wait("the store lists zone", until: { library.store.contains { $0.id == "zone" } })
    }

    func testASearchEndsWithTheCountOfMatchesInTheOtherTabWhichSwitchesWithTheSameQuery() async throws {
        try await arrange()

        model.searchLibrary("a")

        XCTAssertEqual(library.elsewhere, LibraryElsewhere(tab: .store, count: 1))
        XCTAssertEqual(library.elsewhere?.title, "1 Result in the Store")
        model.show(tab: .store)
        XCTAssertEqual(library.query, "a")
        XCTAssertEqual(library.items.map(\.id), ["paste"])
        XCTAssertEqual(library.elsewhere?.tab, .library)
        XCTAssertEqual(library.elsewhere?.title.hasSuffix("in Your Library"), true)
        model.searchLibrary("")
        XCTAssertNil(library.elsewhere)
    }

    func testTheListHidesAndShowsOnTheMoveMotion() async throws {
        try await arrange()
        XCTAssertTrue(library.isListShown)

        host.motions = []

        model.showList(false)

        XCTAssertFalse(library.isListShown)
        model.showList(true)
        XCTAssertTrue(library.isListShown)
        XCTAssertEqual(host.motions, [.move, .move])
    }

    func testTheListToolsLeaveTheToolbarAsTheListStartsToCloseAndComeBackOnceItHasOpened() async throws {
        try await arrange()
        host.heldEnds = []

        model.showList(false)

        XCTAssertFalse(library.isListShown)
        XCTAssertFalse(library.areListToolsShown)
        host.heldEnds?.forEach { $0() }
        host.heldEnds = []

        model.showList(true)
        XCTAssertTrue(library.isListShown)
        XCTAssertFalse(library.areListToolsShown)
        host.heldEnds?.forEach { $0() }
        host.heldEnds = []
        XCTAssertTrue(library.areListToolsShown)

        model.showList(false)
        model.showList(true)
        host.heldEnds?.forEach { $0() }
        XCTAssertTrue(library.areListToolsShown)
    }

    func testThePaneToolsLeaveTheToolbarAsThePaneStartsToCloseAndComeBackOnceItHasOpened() async throws {
        try await arrange()
        host.heldEnds = []

        model.showPane(false)

        XCTAssertFalse(library.isPaneShown)
        XCTAssertFalse(library.arePaneToolsShown)
        host.heldEnds?.forEach { $0() }
        host.heldEnds = []

        model.showPane(true)
        XCTAssertTrue(library.isPaneShown)
        XCTAssertFalse(library.arePaneToolsShown)
        host.heldEnds?.forEach { $0() }
        host.heldEnds = []
        XCTAssertTrue(library.arePaneToolsShown)

        model.showPane(false)
        model.showPane(true)
        host.heldEnds?.forEach { $0() }
        XCTAssertTrue(library.arePaneToolsShown)
    }
}
