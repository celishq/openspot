import XCTest
@testable import OpenspotCore

@MainActor
final class HubTabTests: PanelCase {
    override func setUpFolder() throws {
        try "#!/bin/sh\necho one\n".writeScript(to: storeCopy.appendingPathComponent("clock.spot/clock.sh"), toml: "title = 'Clock'\ndetail = 'Tells the time'")
        try "#!/bin/sh\necho one\n".writeScript(to: storeCopy.appendingPathComponent("paste.spot/paste.sh"), toml: "title = 'Paste'")
        try keepStore()
    }

    private func openHub() async throws {
        try script("alpha", toml: "title = 'Alpha'", "")
        try script("beta", toml: "title = 'Beta'", "")
        await model.reload()
        model.openHub()
        try await wait("Discover lists the store", until: { hub.store.count == 2 })
    }

    func testEachTabKeepsItsPickScrollAndFoldsAcrossASwitchAndAReopenWhichOpensTheSpotsTabUnlessToldOtherwise() async throws {
        try await openHub()
        model.pick("beta")
        hub.keep(listOffset: 80)

        model.show(tab: .store)

        XCTAssertEqual(hub.tab, .store)
        XCTAssertEqual(hub.listStart, .top)
        XCTAssertTrue(hub.items.allSatisfy { if case .store = $0.kind { true } else { false } })
        model.pick("paste")
        hub.keep(listOffset: 40)
        model.show(tab: .spots)
        XCTAssertEqual(hub.selection.picked, "beta")
        XCTAssertEqual(hub.listStart, .offset(80))
        model.show(tab: .store)
        XCTAssertEqual(hub.selection.picked, "paste")
        XCTAssertEqual(hub.listStart, .offset(40))
        model.closeHub(givesPanel: true)
        model.openHub()
        XCTAssertEqual(hub.tab, .spots)
        XCTAssertEqual(hub.selection.picked, "beta")
        XCTAssertEqual(hub.listStart, .offset(80))
        model.closeHub(givesPanel: true)
        model.openHub(at: .store)
        XCTAssertEqual(hub.tab, .store)
        XCTAssertEqual(hub.selection.picked, "paste")
        XCTAssertEqual(hub.listStart, .offset(40))
    }

    func testAStoreOpenedFromAFolderLandsInTheStoreTabWithNoBackStepToSpots() async throws {
        let extra = folder.appendingPathComponent("extra", isDirectory: true)
        try "#!/bin/sh\necho one\n".writeScript(to: extra.appendingPathComponent("zone.spot/zone.sh"), toml: "title = 'Zone'")
        try script("alpha", toml: "title = 'Alpha'", "")
        await model.reload()

        let isShown = await model.showStore(source: extra.appendingPathComponent("zone.spot").path)

        XCTAssertTrue(isShown)
        XCTAssertEqual(hub.tab, .store)
        model.goBack()
        XCTAssertEqual(hub.tab, .store)
    }

    func testAReleaseOpensRightAfterAnotherOneWasJudged() async throws {
        try await openHub()
        for id in ["clock", "paste"] {
            let next = folder.appendingPathComponent("next", isDirectory: true)
            try "#!/bin/sh\necho two\n".writeScript(to: next.appendingPathComponent("\(id).spot/\(id).sh"), toml: "title = 'Next \(id)'")
            let file = folder.appendingPathComponent("\(id).spot")
            try SpotPackage(paths: ["\(id).spot"], in: next).zip(to: file)
            let source = try StoreSource(file: file)

            _ = try await model.showStore(proposal: id, title: id) { source }

            XCTAssertEqual(hub.pickedItem?.store?.proposal?.state, .waiting, id)
            XCTAssertEqual(hub.selection.picked, id)
            hub.change(id, to: .judged(.approved))
        }
    }

    func testASpotPickedWhileAReleaseOpensOverItShowsItsPage() async throws {
        try await openHub()
        model.closeHub(givesPanel: true)
        let (gate, hold) = AsyncStream.makeStream(of: Void.self)
        let opening = Task {
            try await model.showStore(proposal: "next", title: "Next") {
                for await _ in gate {}
                throw SpotError.fault("no release")
            }
        }
        try await wait("the release that opens") { self.hub.opening != nil }
        try await wait("the store under it") { self.hub.tab == .store && self.hub.pickedItem != nil }
        let covered = try XCTUnwrap(hub.selection.picked)

        model.pick(covered)

        XCTAssertNil(hub.opening)
        try await wait("the page of the spot under it") { self.model.hubStore?.page?.id == covered }
        hold.finish()
        _ = await opening.result
    }

    func testAListThatReportsTheSelectionItShowsKeepsTheReleaseThatOpens() async throws {
        try await openHub()
        model.show(tab: .store)
        model.closeHub(givesPanel: true)
        let (gate, hold) = AsyncStream.makeStream(of: Void.self)
        let opening = Task {
            try await model.showStore(proposal: "next", title: "Next") {
                for await _ in gate {}
                throw SpotError.fault("no release")
            }
        }
        try await wait("the release that opens") { self.hub.opening != nil }
        try await wait("the store under it") { self.hub.pickedItem != nil }
        let shown = hub.selection.chosen

        model.listSelected(shown)

        XCTAssertEqual(hub.opening?.event, "next")
        let other = try XCTUnwrap(hub.items.first { !shown.contains($0.id) }?.id)
        model.listSelected([other])
        XCTAssertNil(hub.opening)
        XCTAssertEqual(hub.selection.picked, other)
        hold.finish()
        _ = await opening.result
    }

    func testAnOpenThatNamesNoTabReopensTheTabYouLeft() async throws {
        try await openHub()
        model.show(tab: .store)
        model.closeHub(givesPanel: true)

        model.reopenHub(at: nil)

        XCTAssertEqual(hub.tab, .store)
        model.closeHub(givesPanel: true)
        model.reopenHub(at: .settings)
        XCTAssertEqual(hub.tab, .settings)
    }

    func testBackReturnsToTheTabYouLeftAndAStorePageOpensInTheStoreTab() async throws {
        try await openHub()
        model.pick("beta")

        model.show(tab: .store)
        model.goBack()

        XCTAssertEqual(hub.tab, .spots)
        XCTAssertEqual(hub.selection.picked, "beta")
        model.openStorePage("clock")
        XCTAssertEqual(hub.tab, .store)
        XCTAssertEqual(hub.selection.picked, "clock")
        model.openPage(ofSpot: "alpha")
        XCTAssertEqual(hub.tab, .spots)
    }

    func testSettingsIsItsOwnTabOfTheAccountAndOpenspotsPagesAndOpenspotsSettingsOpenThereWhileASpotsOpensInSpots() async throws {
        try await openHub()
        let pages = ["openspot:account", "openspot:general", "openspot:look", "openspot:notifications", "openspot:keyboard", "openspot:context-menu", "openspot:access", "openspot:agents", "openspot:channels", "openspot:developer"]

        XCTAssertEqual(HubTab.allCases, [.settings, .spots, .store])
        XCTAssertEqual(hub.groups.map(\.title), ["On the Panel"])
        XCTAssertFalse(hub.items.contains { pages.contains($0.id) })
        model.show(tab: .settings)
        XCTAssertEqual(hub.items.map(\.id), pages)
        XCTAssertEqual(hub.groups.map(\.title), ["", "", "", ""])
        model.show(tab: .spots)
        model.closeHub(givesPanel: true)
        XCTAssertTrue(model.openSettings())
        XCTAssertEqual(hub.tab, .settings)
        XCTAssertEqual(hub.selection.picked, "openspot:general")
        XCTAssertTrue(model.openSettings(at: .spotOf("alpha")))
        XCTAssertEqual(hub.tab, .spots)
        XCTAssertEqual(hub.selection.picked, "alpha")
        model.openSettingsPage(.account)
        XCTAssertEqual(hub.tab, .settings)
        XCTAssertEqual(hub.selection.picked, "openspot:account")
    }

    func testImportAddsAFolderOfSpotsToTheStoreTab() async throws {
        try await openHub()
        let extra = folder.appendingPathComponent("extra", isDirectory: true)
        try "#!/bin/sh\necho one\n".writeScript(to: extra.appendingPathComponent("zone.spot/zone.sh"), toml: "title = 'Zone'")

        model.importSpots(from: extra)

        try await wait("the store lists zone", until: { hub.store.contains { $0.id == "zone" } })
    }

    func testASearchEndsWithTheCountOfMatchesInTheOtherTabWhichSwitchesWithTheSameQuery() async throws {
        try await openHub()

        model.searchHub("paste")

        XCTAssertEqual(hub.elsewhere, HubElsewhere(tab: .store, count: 1))
        XCTAssertEqual(hub.elsewhere?.title, "1 Result in the Store")
        model.show(tab: .store)
        XCTAssertEqual(hub.search.query, "paste")
        XCTAssertEqual(hub.items.map(\.id), ["paste"])
        model.searchHub("beta")
        XCTAssertEqual(hub.elsewhere?.tab, .spots)
        XCTAssertEqual(hub.elsewhere?.title.hasSuffix("in Your Spots"), true)
        model.searchHub("")
        XCTAssertNil(hub.elsewhere)
    }

    func testASearchInSpotsCountsTheMatchesOfSettingsWhichListsThemInItsTab() async throws {
        try await openHub()
        await model.settingsBook.read()

        model.searchHub("keyboard")

        XCTAssertEqual(hub.elsewhere?.tab, .settings)
        XCTAssertEqual(hub.elsewhere?.title.hasSuffix("in Settings"), true)
        model.show(tab: .settings)
        XCTAssertEqual(hub.items.first?.id, "openspot:keyboard")
    }

    func testTheListHidesAndShowsOnTheMoveMotion() async throws {
        try await openHub()
        XCTAssertTrue(hub.pane.isListShown)

        host.motions = []

        model.showList(false)

        XCTAssertFalse(hub.pane.isListShown)
        model.showList(true)
        XCTAssertTrue(hub.pane.isListShown)
        XCTAssertEqual(host.motions, [.move, .move])
    }
}
