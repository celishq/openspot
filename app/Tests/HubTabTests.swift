import XCTest
@testable import OpenspotCore

@MainActor
final class HubTabTests: PanelCase {
    private var hub: HubBook {
        model.hub
    }

    override func setUpFolder() throws {
        try "#!/bin/sh\necho one\n".writeScript(to: storeCopy.appendingPathComponent("clock.spot/clock.sh"), toml: "title = 'Clock'\ndetail = 'Tells the time'")
        try "#!/bin/sh\necho one\n".writeScript(to: storeCopy.appendingPathComponent("paste.spot/paste.sh"), toml: "title = 'Paste'")
        try keepStore()
    }

    private func arrange() async throws {
        try script("alpha", toml: "title = 'Alpha'", "")
        try script("beta", toml: "title = 'Beta'", "")
        await model.reload()
        model.arrange()
        try await wait("Discover lists the store", until: { hub.store.count == 2 })
    }

    func testEachTabKeepsItsPickScrollAndFoldsAcrossASwitchAndAReopenWhichOpensTheLibraryTabUnlessToldOtherwise() async throws {
        try await arrange()
        model.pick("beta")
        hub.keep(listOffset: 80)

        model.show(tab: .store)

        XCTAssertEqual(hub.tab, .store)
        XCTAssertEqual(hub.listStart, .top)
        XCTAssertTrue(hub.items.allSatisfy { if case .store = $0.kind { true } else { false } })
        model.pick("paste")
        hub.keep(listOffset: 40)
        model.show(tab: .library)
        XCTAssertEqual(hub.picked, "beta")
        XCTAssertEqual(hub.listStart, .offset(80))
        model.show(tab: .store)
        XCTAssertEqual(hub.picked, "paste")
        XCTAssertEqual(hub.listStart, .offset(40))
        model.endArranging(moving: false)
        model.arrange()
        XCTAssertEqual(hub.tab, .library)
        XCTAssertEqual(hub.picked, "beta")
        XCTAssertEqual(hub.listStart, .offset(80))
        model.endArranging(moving: false)
        model.arrange(at: .store)
        XCTAssertEqual(hub.tab, .store)
        XCTAssertEqual(hub.picked, "paste")
        XCTAssertEqual(hub.listStart, .offset(40))
    }

    func testBackReturnsToTheTabYouLeftAndAStorePageOpensInTheStoreTab() async throws {
        try await arrange()
        model.pick("beta")

        model.show(tab: .store)
        model.goBack()

        XCTAssertEqual(hub.tab, .library)
        XCTAssertEqual(hub.picked, "beta")
        model.openStorePage("clock")
        XCTAssertEqual(hub.tab, .store)
        XCTAssertEqual(hub.picked, "clock")
        model.openPage(ofSpot: "alpha")
        XCTAssertEqual(hub.tab, .library)
    }

    func testTheHubListsOpenspotsSettingsUnfoldedFirstThenYourSpotsAndASettingsPageUnfoldsThem() async throws {
        try await arrange()

        XCTAssertEqual(hub.groups.map(\.title), ["Openspot", "On the Panel"])
        XCTAssertEqual(hub.groups.first?.isFolded, false)
        XCTAssertEqual(hub.groups.first?.items.first?.id, "account")
        XCTAssertFalse(hub.items.contains { if case .store = $0.kind { true } else { false } })
        XCTAssertEqual(hub.picked, "alpha")
        model.fold("pinned")
        XCTAssertEqual(hub.groups.first?.isFolded, true)
        XCTAssertTrue(model.openSettings())
        XCTAssertEqual(hub.picked, "openspot:general")
        XCTAssertEqual(hub.groups.first?.isFolded, false)
    }

    func testImportAddsAFolderOfSpotsToTheStoreTab() async throws {
        try await arrange()
        let extra = folder.appendingPathComponent("extra", isDirectory: true)
        try "#!/bin/sh\necho one\n".writeScript(to: extra.appendingPathComponent("zone.spot/zone.sh"), toml: "title = 'Zone'")

        model.importSpots(from: extra)

        try await wait("the store lists zone", until: { hub.store.contains { $0.id == "zone" } })
    }

    func testASearchEndsWithTheCountOfMatchesInTheOtherTabWhichSwitchesWithTheSameQuery() async throws {
        try await arrange()

        model.searchHub("a")

        XCTAssertEqual(hub.elsewhere, HubElsewhere(tab: .store, count: 1))
        XCTAssertEqual(hub.elsewhere?.title, "1 Result in the Store")
        model.show(tab: .store)
        XCTAssertEqual(hub.query, "a")
        XCTAssertEqual(hub.items.map(\.id), ["paste"])
        XCTAssertEqual(hub.elsewhere?.tab, .library)
        XCTAssertEqual(hub.elsewhere?.title.hasSuffix("in Your Library"), true)
        model.searchHub("")
        XCTAssertNil(hub.elsewhere)
    }

    func testTheListHidesAndShowsOnTheMoveMotion() async throws {
        try await arrange()
        XCTAssertTrue(hub.isListShown)

        host.motions = []

        model.showList(false)

        XCTAssertFalse(hub.isListShown)
        model.showList(true)
        XCTAssertTrue(hub.isListShown)
        XCTAssertEqual(host.motions, [.move, .move])
    }
}
