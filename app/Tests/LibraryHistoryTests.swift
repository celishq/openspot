import XCTest
@testable import OpenspotCore

@MainActor
final class LibraryHistoryTests: PanelCase {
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
        try "#!/bin/sh\necho one\n".writeScript(to: shop.appendingPathComponent("clock.spot/clock.sh"), toml: "title = 'Clock'")
        try "#!/bin/sh\necho one\n".writeScript(to: shop.appendingPathComponent("paste.spot/paste.sh"), toml: "title = 'Paste'")
    }

    private func arrange() async throws -> String? {
        for name in ["alpha", "beta", "gamma", "delta"] {
            try script(name, toml: "title = '\(name.capitalized)'", "")
        }
        await model.reload()
        model.arrange()
        try await wait("the store tab lists the store", until: { library.store.count == 2 })
        return library.picked
    }

    private func walkBack() -> [String?] {
        var picks: [String?] = []
        while library.canGoBack {
            model.goBack()
            picks.append(library.picked)
        }
        return picks
    }

    func testAClickAReturnALinkAndATabSwitchEachAddAStop() async throws {
        let first = try await arrange()

        model.pick("beta")
        model.pick("gamma")
        model.show(tab: .store)
        model.openPage(ofSpot: "delta")

        model.goBack()
        XCTAssertEqual(library.tab, .store)
        XCTAssertEqual(walkBack(), ["gamma", "beta", first])
    }

    func testAnArrowASearchFollowAndAPointerAddNoStop() async throws {
        let first = try await arrange()
        model.pick("beta")

        _ = model.movePick(by: 1)
        model.searchLibrary("gam")
        XCTAssertEqual(model.takeSearchKey(ActionKey(name: "down"), editing: .none), .follow)
        XCTAssertEqual(library.picked, "gamma")
        model.choose(["delta"], isKey: true)
        model.pick("alpha")

        XCTAssertEqual(walkBack(), ["beta", first])
        XCTAssertEqual(library.query, "")
    }

    func testTheSamePageTwiceInARowIsOneStop() async throws {
        let first = try await arrange()

        model.pick("beta")
        model.pick("beta")
        model.choose(["beta"])
        model.pick("gamma")

        XCTAssertEqual(walkBack(), ["beta", first])
    }

    func testANewOpenClearsForward() async throws {
        _ = try await arrange()
        model.pick("beta")
        model.pick("gamma")
        model.goBack()
        XCTAssertTrue(library.canGoForward)

        model.pick("delta")

        XCTAssertFalse(library.canGoForward)
        XCTAssertEqual(walkBack().first, "beta")
    }

    func testBackAndForwardRestoreTheTabThePickAndTheScrollOfThatVisit() async throws {
        _ = try await arrange()
        model.pick("beta")
        library.keep(listOffset: 120)
        model.show(tab: .store)
        model.pick("paste")
        library.keep(listOffset: 30)
        model.show(tab: .library)
        XCTAssertTrue(library.canGoBack)

        model.goBack()
        XCTAssertEqual(library.tab, .store)
        XCTAssertEqual(library.picked, "paste")
        XCTAssertEqual(library.listStart, .offset(30))
        model.goBack()
        model.goBack()
        XCTAssertEqual(library.tab, .library)
        XCTAssertEqual(library.picked, "beta")
        XCTAssertEqual(library.listStart, .offset(120))
        model.goForward()
        model.goForward()
        XCTAssertEqual(library.tab, .store)
        XCTAssertEqual(library.picked, "paste")
        XCTAssertEqual(library.listStart, .offset(30))
    }

    func testBackGoesThroughTheOpenPathSoItUnfoldsTheRowAndShowsItsPage() async throws {
        _ = try await arrange()
        model.pick("beta")
        model.pick("account")
        let group = try XCTUnwrap(library.groups.first { $0.items.contains { $0.id == "beta" } })
        model.fold(group.id)

        model.goBack()

        XCTAssertEqual(library.picked, "beta")
        XCTAssertEqual(library.groups.first { $0.id == group.id }?.isFolded, false)
        XCTAssertEqual(model.settingsBook.page, .spotOf("beta"))
    }

    func testASettingsLinkInsideALibraryPageShowsTheLinkedPageAndBackReturns() async throws {
        _ = try await arrange()
        let access = SpotsModel.item(of: .access)
        model.pick(access)

        model.openSettingsPage(.accessOf(.screen))
        XCTAssertEqual(library.picked, access)
        XCTAssertEqual(model.settingsBook.page, .accessOf(.screen))
        model.openSettingsPage(.spotOf("beta"))
        XCTAssertEqual(library.picked, "beta")
        XCTAssertEqual(model.settingsBook.page, .spotOf("beta"))

        model.goBack()
        XCTAssertEqual(library.picked, access)
        XCTAssertEqual(model.settingsBook.page, .accessOf(.screen))
        model.goBack()
        XCTAssertEqual(library.picked, access)
        XCTAssertEqual(model.settingsBook.page, .top(.access))
        model.goForward()
        XCTAssertEqual(model.settingsBook.page, .accessOf(.screen))
    }

    func testAPressThatOpensTheLibraryAtASpotLoadsItsPageOnce() async throws {
        let meter = LibraryMeter()
        try await LibraryMeter.$meter.withValue(meter) {
            _ = try await arrange()
            model.endArranging()
            let loads = meter.pageLoads

            model.openPage(ofSpot: "gamma")

            XCTAssertEqual(meter.pageLoads, loads + 1)
            XCTAssertEqual(library.picked, "gamma")
            XCTAssertEqual(model.settingsBook.page, .spotOf("gamma"))
        }
    }

    func testASecondOpenInLibraryForTheSameSpotScrollsAgain() async throws {
        _ = try await arrange()
        model.openPage(ofSpot: "gamma")
        library.keep(listOffset: 500)
        nonisolated(unsafe) var isTold = false
        withObservationTracking {
            _ = library.listGoes
        } onChange: { isTold = true }

        model.openPage(ofSpot: "gamma")

        XCTAssertTrue(isTold)
        XCTAssertEqual(library.listStart, .row("gamma"))
    }
}
