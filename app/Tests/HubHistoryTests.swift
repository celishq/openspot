import XCTest
@testable import OpenspotCore

@MainActor
final class HubHistoryTests: PanelCase {
    override func setUpFolder() throws {
        try "#!/bin/sh\necho one\n".writeScript(to: storeCopy.appendingPathComponent("clock.spot/clock.sh"), toml: "title = 'Clock'")
        try "#!/bin/sh\necho one\n".writeScript(to: storeCopy.appendingPathComponent("paste.spot/paste.sh"), toml: "title = 'Paste'")
        try keepStore()
    }

    private func openHub() async throws -> String? {
        for name in ["alpha", "beta", "gamma", "delta"] {
            try script(name, toml: "title = '\(name.capitalized)'", "")
        }
        await model.reload()
        model.openHub()
        try await wait("the store tab lists the store", until: { hub.store.count == 2 })
        return hub.selection.picked
    }

    private func walkBack() -> [String?] {
        var picks: [String?] = []
        while hub.trail.canGoBack {
            model.goBack()
            picks.append(hub.selection.picked)
        }
        return picks
    }

    func testAClickAReturnALinkAndATabSwitchEachAddAStop() async throws {
        let first = try await openHub()

        model.pick("beta")
        model.pick("gamma")
        model.show(tab: .store)
        model.openPage(ofSpot: "delta")

        model.goBack()
        XCTAssertEqual(hub.tab, .store)
        XCTAssertEqual(walkBack(), ["gamma", "beta", first])
    }

    func testAnArrowASearchFollowAndAPointerAddNoStop() async throws {
        let first = try await openHub()
        model.pick("beta")

        _ = model.movePick(by: 1)
        model.searchHub("gam")
        XCTAssertEqual(model.takeSearchKey(ActionKey(name: "down"), editing: .none), .follow)
        XCTAssertEqual(hub.selection.picked, "gamma")
        model.choose(["delta"], isKey: true)
        model.pick("alpha")

        XCTAssertEqual(walkBack(), ["beta", first])
        XCTAssertEqual(hub.search.query, "")
    }

    func testTheSamePageTwiceInARowIsOneStop() async throws {
        let first = try await openHub()

        model.pick("beta")
        model.pick("beta")
        model.choose(["beta"])
        model.pick("gamma")

        XCTAssertEqual(walkBack(), ["beta", first])
    }

    func testANewOpenClearsForward() async throws {
        _ = try await openHub()
        model.pick("beta")
        model.pick("gamma")
        model.goBack()
        XCTAssertTrue(hub.trail.canGoForward)

        model.pick("delta")

        XCTAssertFalse(hub.trail.canGoForward)
        XCTAssertEqual(walkBack().first, "beta")
    }

    func testBackAndForwardRestoreTheTabThePickAndTheScrollOfThatVisit() async throws {
        _ = try await openHub()
        model.pick("beta")
        hub.keep(listOffset: 120)
        model.show(tab: .store)
        model.pick("paste")
        hub.keep(listOffset: 30)
        model.show(tab: .spots)
        XCTAssertTrue(hub.trail.canGoBack)

        model.goBack()
        XCTAssertEqual(hub.tab, .store)
        XCTAssertEqual(hub.selection.picked, "paste")
        XCTAssertEqual(hub.listStart, .offset(30))
        model.goBack()
        model.goBack()
        XCTAssertEqual(hub.tab, .spots)
        XCTAssertEqual(hub.selection.picked, "beta")
        XCTAssertEqual(hub.listStart, .offset(120))
        model.goForward()
        model.goForward()
        XCTAssertEqual(hub.tab, .store)
        XCTAssertEqual(hub.selection.picked, "paste")
        XCTAssertEqual(hub.listStart, .offset(30))
    }

    func testBackGoesThroughTheOpenPathSoItUnfoldsTheRowAndShowsItsPage() async throws {
        _ = try await openHub()
        model.pick("beta")
        let group = try XCTUnwrap(hub.groups.first { $0.items.contains { $0.id == "beta" } })
        model.fold(group.id)
        model.openSettingsPage(.account)

        model.goBack()

        XCTAssertEqual(hub.selection.picked, "beta")
        XCTAssertEqual(hub.groups.first { $0.id == group.id }?.isFolded, false)
        XCTAssertEqual(model.openPage, .spotOf("beta"))
    }

    func testASettingsLinkInsideAHubPageShowsTheLinkedPageAndBackReturns() async throws {
        _ = try await openHub()
        let access = SpotsModel.item(of: .access)
        model.show(tab: .settings)
        model.pick(access)

        model.openSettingsPage(.accessOf(.screen))
        XCTAssertEqual(hub.selection.picked, access)
        XCTAssertEqual(model.openPage, .accessOf(.screen))
        model.openSettingsPage(.spotOf("beta"))
        XCTAssertEqual(hub.selection.picked, "beta")
        XCTAssertEqual(model.openPage, .spotOf("beta"))

        model.goBack()
        XCTAssertEqual(hub.selection.picked, access)
        XCTAssertEqual(model.openPage, .accessOf(.screen))
        model.goBack()
        XCTAssertEqual(hub.selection.picked, access)
        XCTAssertEqual(model.openPage, .top(.access))
        model.goForward()
        XCTAssertEqual(model.openPage, .accessOf(.screen))
    }

    func testAPressThatOpensTheHubAtASpotLoadsItsPageOnce() async throws {
        let meter = HubMeter()
        try await HubMeter.$meter.withValue(meter) {
            _ = try await openHub()
            model.closeHub(givesPanel: true)
            let loads = meter.pageLoads

            model.openPage(ofSpot: "gamma")

            XCTAssertEqual(meter.pageLoads, loads + 1)
            XCTAssertEqual(hub.selection.picked, "gamma")
            XCTAssertEqual(model.openPage, .spotOf("gamma"))
        }
    }

    func testASecondOpenInHubForTheSameSpotScrollsAgain() async throws {
        _ = try await openHub()
        model.openPage(ofSpot: "gamma")
        hub.keep(listOffset: 500)
        nonisolated(unsafe) var isTold = false
        withObservationTracking {
            _ = hub.listGoes
        } onChange: { isTold = true }

        model.openPage(ofSpot: "gamma")

        XCTAssertTrue(isTold)
        XCTAssertEqual(hub.listStart, .row("gamma"))
    }

    private func delete(_ name: String) async throws {
        try FileManager.default.removeItem(at: spots.spotFile(name).deletingLastPathComponent())
        await model.reload()
        XCTAssertNil(hub.installed.first { $0.id == name })
    }

    func testBackAndForwardPassASpotThatIsGone() async throws {
        let first = try await openHub()
        for name in ["beta", "gamma", "delta"] { model.pick(name) }

        try await delete("gamma")
        model.goBack()
        XCTAssertEqual(hub.selection.picked, "beta")
        XCTAssertEqual(model.openPage, .spotOf("beta"))
        model.goForward()
        XCTAssertEqual(hub.selection.picked, "delta")
        XCTAssertEqual(walkBack(), ["beta", first])
    }

    func testBackIsOffWhenEachStopBehindIsGone() async throws {
        let picked = try await openHub()
        let first = try XCTUnwrap(picked)
        model.pick(first == "beta" ? "gamma" : "beta")
        XCTAssertTrue(hub.trail.canGoBack)

        try await delete(first)

        XCTAssertFalse(hub.trail.canGoBack)
    }
}
