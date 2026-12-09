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
        model.arrange()
    }

    func testArrangeListsTheSpotsOfTheBuiltInStore() async throws {
        try await arrange()

        try await wait("the store lists its spots", until: { Set(listed) == ["clock", "paste"] })
    }

    func testTheStoreIsReadAheadSoItsListIsInThePressAndNothingReachesTheLibraryAfterIt() async throws {
        model.panelWillShow()
        let store = try XCTUnwrap(model.storeAhead)
        try await wait("the store reads its shelves ahead", until: { store.reads > 0 })
        host.heldEnds = []

        model.arrange()
        nonisolated(unsafe) var writes = 0
        withObservationTracking({
            _ = store.cards
            _ = store.mine
            _ = model.manage.store
        }, onChange: { writes += 1 })

        XCTAssertTrue(model.arrangeStore === store)
        XCTAssertEqual(Set(listed), ["clock", "paste"])
        XCTAssertEqual(Set(model.manage.store.map(\.id)), ["clock", "paste"])
        try await wait("the move has started", until: { model.isPanelOverPane })
        host.heldEnds?.forEach { $0() }
        host.heldEnds = nil
        try await wait("the panel lands", until: { model.isPanelInLibrary })
        XCTAssertEqual(store.reads, 1)
        XCTAssertEqual(writes, 0)
    }

    func testAfterThePressOnlyTheEndOfTheMoveReachesTheLibrary() async throws {
        try TestSpot(toml: "title = 'Notes'", body: "").write(to: spots.spotFile("notes"))
        await model.reload()
        model.runs.api = CommandAPI(mac: Mac(), places: model.files, app: ModelApp(model: model), runs: model.runs)
        model.isShown = true
        model.panelWillShow()
        let book = model.settingsBook
        let store = try XCTUnwrap(model.storeAhead)
        try await wait("the Library's data is read ahead", until: { store.reads > 0 && book.spots.standing("notes") != nil && !book.isReading })
        host.heldEnds = []
        host.motions = []
        model.arrange()
        let pressMotions = host.motions
        nonisolated(unsafe) var told: [String] = []
        func watch(_ name: String, _ read: @escaping @MainActor () -> Void) {
            withObservationTracking(read, onChange: { told.append(name) })
        }
        watch("content") {
            _ = book.spots
            _ = book.rows
            _ = book.access
            _ = book.account
            _ = self.model.manage.items
            _ = self.model.manage.store
            _ = store.cards
            _ = store.sources
        }
        watch("move") {
            _ = self.model.isPanelOverPane
            _ = self.model.arranging
        }
        watch("landing") { _ = self.model.isPanelInLibrary }
        let builds = book.builds
        let reads = store.reads

        try await wait("the move is under way", until: { host.heldEnds?.isEmpty == false })
        XCTAssertEqual(told, [])
        host.heldEnds?.forEach { $0() }
        host.heldEnds = nil

        XCTAssertEqual(pressMotions, [.move, .move])
        XCTAssertEqual(host.motions, [.move, .move])
        XCTAssertEqual(told, ["landing"])
        XCTAssertEqual(book.builds, builds)
        XCTAssertEqual(store.reads, reads)
    }

    func testASampleThatChangesTellsNoReaderOfTheLibraryList() async throws {
        let sample = shop.appendingPathComponent("clock.spot/samples/1-late.frame")
        try FileManager.default.createDirectory(at: sample.deletingLastPathComponent(), withIntermediateDirectories: true)
        try "frame=\n\ntext=late\nclass=hidden card:flex\nvalue=Late\n".write(to: sample, atomically: true, encoding: .utf8)
        try await arrange()
        let store = try XCTUnwrap(model.arrangeStore)
        try await wait("the store lists its spots", until: { Set(listed) == ["clock", "paste"] })
        model.show(tab: .store)
        try await wait("the store tab lists its spots", until: { model.manage.items.contains { $0.id == "clock" } })
        let old = store.offered.first { $0.id == "clock" }?.samples
        nonisolated(unsafe) var tells = 0
        withObservationTracking({
            _ = model.manage.items
            _ = model.manage.groups
        }, onChange: { tells += 1 })
        try "frame=\n\ntext=late\nclass=hidden card:flex\nvalue=Later\n".write(to: sample, atomically: true, encoding: .utf8)

        await store.read()

        XCTAssertNotEqual(store.offered.first { $0.id == "clock" }?.samples, old)
        XCTAssertEqual(tells, 0)
    }

    func testAStorePageSumsUpTheSpotAndNamesItsFacts() async throws {
        try await arrange()
        let store = try XCTUnwrap(model.arrangeStore)
        try await wait("the store lists its spots", until: { listed.count == 2 })

        await store.open("clock")

        let page = try XCTUnwrap(store.page)
        XCTAssertEqual(page.summary, "Tells the time")
        XCTAssertEqual(page.storeFacts.author, "Unsigned")
        XCTAssertNotNil(page.storeFacts.date)
    }

    func testAnUnsignedSpotOpensNoSigningHistory() async throws {
        try await arrange()
        model.pick("alpha")
        try await wait("the about of alpha", until: { model.arrangeStore?.about?.id == "alpha" })

        model.showSigners(of: "alpha")

        XCTAssertNil(model.manage.signers)
        XCTAssertNil(model.signersPage)
    }

    func testAStorePageReadAheadShowsAtThePressThatPicksIt() async throws {
        try await arrange()
        let store = try XCTUnwrap(model.arrangeStore)
        try await wait("the store reads its pages ahead", until: { store.keeps("clock") && store.keeps("paste") })
        model.show(tab: .store)

        model.pick("paste")

        XCTAssertEqual(store.page?.id, "paste")
        XCTAssertEqual(store.page?.spot.name, "Paste")
    }

    func testAKeptStorePageGoesWhenItsSpotChanges() async throws {
        try await arrange()
        let store = try XCTUnwrap(model.arrangeStore)
        try await wait("the store reads its pages ahead", until: { store.keeps("paste") })

        try "#!/bin/sh\necho one\n".writeScript(to: shop.appendingPathComponent("paste.spot/paste.sh"), toml: "title = 'Paste'\ndetail = 'Pastes again'")
        await store.read()

        try await wait("the store reads the changed page", until: { store.keeps("paste") && store.kept("paste")?.summary == "Pastes again" })
    }

    func testImportOfASpotFileOpensItsPageAndInstallsNothing() async throws {
        try await arrange()
        try await wait("the store lists its spots", until: { listed.count == 2 })
        let given = folder.appendingPathComponent("given", isDirectory: true)
        try "#!/bin/sh\necho one\n".writeScript(to: given.appendingPathComponent("tide.spot/tide.sh"), toml: "title = 'Tide'")
        let file = folder.appendingPathComponent("Tide.spot")
        try SpotPackage(paths: ["tide.spot"], in: given).zip(to: file)

        model.importSpots(from: file)

        try await wait("the page of tide", until: { model.manage.picked == "tide" && model.arrangeStore?.page?.id == "tide" })
        XCTAssertFalse(model.hasSpot("tide"))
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

        await store.open("clock")
        await store.installPage()

        try await wait("clock lands first on the panel", until: {
            model.visible.firstIndex { $0.id == "clock" }.map { model.placements[$0].cell } == PanelCell(row: 0, column: 0)
        })
    }

    func testSettingsOpensInManageOverArrange() async throws {
        _ = model.openSettings()

        XCTAssertEqual(model.arranging, .full)
        XCTAssertEqual(model.manage.picked, "openspot:general")
    }

    func testAClickOnACardInArrangeOpensItsRowInManage() async throws {
        try await arrange()
        XCTAssertTrue(model.visible.contains { $0.id == "alpha" })

        model.tap("alpha")

        XCTAssertEqual(model.manage.picked, "alpha")
        XCTAssertFalse(model.manage.isAboutOpen)
        XCTAssertEqual(model.arranging, .full)
    }

    func testDiscoverListsTheSpotsOfTheStore() async throws {
        try await arrange()

        try await wait("Discover lists the store", until: { Set(model.manage.store.map(\.id)) == ["clock", "paste"] })
        XCTAssertEqual(model.manage.store.first { $0.id == "clock" }?.line, "Tells the time")
    }

    func testAStoreSpotOpensItsAboutPageAndGetPutsItFirstOnThePanel() async throws {
        try await arrange()
        try await wait("Discover lists the store", until: { !model.manage.store.isEmpty })

        model.openStorePage("clock")

        XCTAssertEqual(model.manage.picked, "clock")
        try await wait("the page of clock", until: { model.arrangeStore?.page?.id == "clock" })
        model.getPicked()
        try await wait("clock lands first on the panel", until: {
            model.visible.firstIndex { $0.id == "clock" }.map { model.placements[$0].cell } == PanelCell(row: 0, column: 0)
        })
    }

    func testTheMainButtonOfAStoreSpotIsGetThenItsInstallThenItsPlaceOnThePanel() async throws {
        try await arrange()
        try await wait("Discover lists the store", until: { !model.manage.store.isEmpty })
        model.openStorePage("clock")
        try await wait("the page of clock", until: { model.arrangeStore?.page?.id == "clock" })
        XCTAssertEqual(model.manage.pickedItem?.offer, .get)

        model.takeOffer()

        XCTAssertEqual(model.manage.pickedItem?.offer, .installing)
        try await wait("clock is on the panel", until: { model.manage.pickedItem?.offer == .panel(.remove) })
        model.takeOffer()
        XCTAssertEqual(model.manage.pickedItem?.offer, .panel(.add))
    }

    func testTheStorePageOfASpotYouHaveOpensItsOwnPageInTheLibrary() async throws {
        try await arrange()
        try await wait("Discover lists the store", until: { !model.manage.store.isEmpty })
        model.openStorePage("clock")
        try await wait("the page of clock", until: { model.arrangeStore?.page?.id == "clock" })
        model.takeOffer()
        try await wait("clock is yours", until: { model.manage.pickedItem?.action == .openInLibrary })
        XCTAssertEqual(model.manage.pickedItem?.action?.title, "Open in Library")

        model.takeAction()

        XCTAssertEqual(model.manage.tab, .library)
        XCTAssertEqual(model.manage.picked, "clock")
        XCTAssertEqual(model.manage.pickedItem?.isYours, true)
    }

    func testEachLineOfWhatAStoreSpotCanDoHasItsOwnSymbol() async throws {
        try await arrange()
        let store = try XCTUnwrap(model.arrangeStore)
        try await wait("the store lists its spots", until: { listed.count == 2 })

        await store.open("clock")

        let symbols = try XCTUnwrap(store.page).trust.map(\.symbol)
        XCTAssertFalse(symbols.isEmpty)
        XCTAssertEqual(Set(symbols).count, symbols.count)
    }

    func testARowThatOpensTheStoreLandsOnTheStoreTabAndTheLibraryStaysOpenWhenItsRunEnds() async throws {
        takeCalls()
        try """
        export default {
          search({ "openspot.query": text }) { return `item=${text}\\ntitle=Look in the Store for ${text}\\n` },
          press() { openspot.call(["store", "open"]) },
        }
        """.writeInline(to: spots.spotFile("shop", extension: "js"), toml: "title = 'Shop'\n[on]\nsearch = true")
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()
        model.search("clock")
        try await wait("the row of the Store", until: { model.visible.first?.id == "shop\nclock" })

        model.runSelected()

        try await wait("the Store tab", until: { model.manage.tab == .store && model.arranging == .full })
        try await wait("the run ends", until: { model.closingPick == nil })
        XCTAssertEqual(model.arranging, .full)
        XCTAssertEqual(model.manage.tab, .store)
    }

    func testShowStoreWithNoIdOrWordsOpensTheStoreTab() async throws {
        try await arrange()

        let opened = await model.showStore(nil, search: nil)

        XCTAssertTrue(opened)
        XCTAssertEqual(model.manage.tab, .store)
    }

    func testShowStoreOpensTheSpotInDiscover() async throws {
        try await arrange()

        let opened = await model.showStore("clock", search: nil)

        XCTAssertTrue(opened)
        XCTAssertEqual(model.manage.picked, "clock")
    }

    func testShowStoreWithWordsPutsThemInTheSearchOfManage() async throws {
        try await arrange()

        let opened = await model.showStore(nil, search: "clock")

        XCTAssertTrue(opened)
        XCTAssertEqual(model.manage.query, "clock")
    }

    func testShowInStoreOpensTheAboutOfYourSpotUnderItsSettings() async throws {
        try await arrange()
        try await wait("the store lists its spots", until: { !listed.isEmpty })
        model.openPage(ofSpot: "alpha")
        XCTAssertFalse(model.manage.isAboutOpen)

        model.openStorePage("alpha")

        XCTAssertTrue(model.manage.isAboutOpen)
        XCTAssertEqual(model.settingsBook.page, .spotOf("alpha"))
        try await wait("the about of alpha", until: { model.arrangeStore?.about?.id == "alpha" })
    }

    func testTheLibraryStaysOpenWithItsPageWhileSystemSettingsIsInFront() async throws {
        try await arrange()
        model.openPage(ofSpot: "alpha")

        model.frontAppChanged(to: SpotsModel.settingsApp)

        XCTAssertEqual(host.dismissals, 0)
        XCTAssertEqual(model.arranging, .full)
        XCTAssertEqual(model.manage.picked, "alpha")
    }
}
