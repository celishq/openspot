import XCTest
@testable import OpenspotCore

@MainActor
final class ManageHistoryTests: PanelCase {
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
        try "#!/bin/sh\necho one\n".writeScript(to: shop.appendingPathComponent("clock.spot/clock.sh"), toml: "title = 'Clock'")
        try "#!/bin/sh\necho one\n".writeScript(to: shop.appendingPathComponent("paste.spot/paste.sh"), toml: "title = 'Paste'")
    }

    private func arrange() async throws -> String? {
        for name in ["alpha", "beta", "gamma", "delta"] {
            try script(name, toml: "title = '\(name.capitalized)'", "")
        }
        await model.reload()
        model.arrange()
        try await wait("the store tab lists the store", until: { manage.store.count == 2 })
        return manage.picked
    }

    private func walkBack() -> [String?] {
        var picks: [String?] = []
        while manage.canGoBack {
            model.goBack()
            picks.append(manage.picked)
        }
        return picks
    }

    func testAClickAReturnALinkAndATabSwitchEachAddAStop() async throws {
        let first = try await arrange()

        model.pick("beta")
        model.openItem("gamma")
        model.show(tab: .store)
        model.openPage(ofSpot: "delta")

        model.goBack()
        XCTAssertEqual(manage.tab, .store)
        XCTAssertEqual(walkBack(), ["gamma", "beta", first])
    }

    func testAnArrowASearchFollowAndAPointerAddNoStop() async throws {
        let first = try await arrange()
        model.pick("beta")

        _ = model.movePick(by: 1)
        model.searchManage("gam")
        XCTAssertEqual(model.takeSearchKey(ActionKey(name: "down"), isTyping: false), .follow)
        XCTAssertEqual(manage.picked, "gamma")
        model.choose(["delta"], isKey: true)
        model.pick("alpha")

        XCTAssertEqual(walkBack(), ["beta", first])
        XCTAssertEqual(manage.query, "")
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
        XCTAssertTrue(manage.canGoForward)

        model.pick("delta")

        XCTAssertFalse(manage.canGoForward)
        XCTAssertEqual(walkBack().first, "beta")
    }

    func testBackAndForwardRestoreTheTabThePickAndTheScrollOfThatVisit() async throws {
        _ = try await arrange()
        model.pick("beta")
        manage.keep(listOffset: 120)
        model.show(tab: .store)
        model.pick("paste")
        manage.keep(listOffset: 30)
        model.show(tab: .library)

        model.goBack()
        XCTAssertEqual(manage.tab, .store)
        XCTAssertEqual(manage.picked, "paste")
        XCTAssertEqual(manage.listStart, .offset(30))
        model.goBack()
        model.goBack()
        XCTAssertEqual(manage.tab, .library)
        XCTAssertEqual(manage.picked, "beta")
        XCTAssertEqual(manage.listStart, .offset(120))
        model.goForward()
        model.goForward()
        XCTAssertEqual(manage.tab, .store)
        XCTAssertEqual(manage.picked, "paste")
        XCTAssertEqual(manage.listStart, .offset(30))
    }

    func testBackGoesThroughTheOpenPathSoItUnfoldsTheRowAndShowsItsPage() async throws {
        _ = try await arrange()
        model.pick("beta")
        model.pick("account")
        let group = try XCTUnwrap(manage.groups.first { $0.items.contains { $0.id == "beta" } })
        model.fold(group.id)

        model.goBack()

        XCTAssertEqual(manage.picked, "beta")
        XCTAssertEqual(manage.groups.first { $0.id == group.id }?.isFolded, false)
        XCTAssertEqual(model.settingsBook.page, .spotOf("beta"))
    }
}
