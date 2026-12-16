import XCTest
@testable import OpenspotCore

@MainActor
final class ArrangeStoreTests: PanelCase {
    override func setUpFolder() throws {
        try "#!/bin/sh\necho one\n".writeScript(to: storeCopy.appendingPathComponent("clock.spot/clock.sh"), toml: "title = 'Clock'\ndetail = 'Tells the time'")
        try "#!/bin/sh\necho one\n".writeScript(to: storeCopy.appendingPathComponent("paste.spot/paste.sh"), toml: "title = 'Paste'")
        try keepStore()
    }

    private var listed: [String] {
        model.hubStore?.offered.map(\.id) ?? []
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

    func testTheStoreIsReadAheadSoItsListIsInThePressAndNothingReachesTheHubAfterIt() async throws {
        model.panelWillShow()
        let store = try XCTUnwrap(model.storeAhead)
        try await wait("the store reads its shelves ahead", until: { store.reads > 0 })
        host.heldEnds = []

        model.arrange()
        nonisolated(unsafe) var writes = 0
        withObservationTracking({
            _ = store.cards
            _ = store.mine
            _ = model.hub.store
        }, onChange: { writes += 1 })

        XCTAssertTrue(model.hubStore === store)
        XCTAssertEqual(Set(listed), ["clock", "paste"])
        XCTAssertEqual(Set(model.hub.store.map(\.id)), ["clock", "paste"])
        try await wait("the move has started", until: { model.hubDock == .movingIn })
        host.heldEnds?.forEach { $0() }
        host.heldEnds = nil
        try await wait("the copy shows", until: { model.hubDock == .inHub })
        XCTAssertEqual(store.reads, 1)
        XCTAssertEqual(writes, 0)
    }

    func testAfterThePressOnlyTheEndOfTheMoveReachesTheHub() async throws {
        try TestSpot(toml: "title = 'Notes'", body: "").write(to: spots.spotFile("notes"))
        await model.reload()
        listen(CommandAPI(mac: Mac(), places: model.files, app: ModelApp(model: model), runs: model.runs))
        model.isShown = true
        model.panelWillShow()
        let book = model.settingsBook
        let store = try XCTUnwrap(model.storeAhead)
        try await wait("the Hub's data is read ahead", until: { store.reads > 0 && book.spots.standing("notes") != nil && !book.isReading })
        host.heldEnds = []
        host.motions = []
        model.arrange()
        let pressMotions = host.motions
        try await wait("the dock starts on the frame after the window opens", until: { model.hubDock == .movingIn })
        nonisolated(unsafe) var told: [String] = []
        func watch(_ name: String, _ read: @escaping @MainActor () -> Void) {
            withObservationTracking(read, onChange: { told.append(name) })
        }
        watch("content") {
            _ = book.spots
            _ = book.rows
            _ = book.access
            _ = book.account
            _ = self.model.hub.items
            _ = self.model.hub.store
            _ = store.cards
            _ = store.sources
        }
        watch("move") { _ = self.model.arranging }
        watch("landing") { _ = self.model.hubDock }
        let builds = book.builds
        let reads = store.reads

        try await wait("the move is under way and the window's content has faded in", until: { host.heldEnds?.isEmpty == false && self.model.hub.isFilled })
        XCTAssertEqual(told, [])
        host.heldEnds?.forEach { $0() }
        host.heldEnds = nil

        XCTAssertEqual(pressMotions, [nil])
        XCTAssertEqual(host.motions, [nil, nil, nil])
        XCTAssertEqual(host.flights, [true])
        XCTAssertEqual(told, ["landing"])
        XCTAssertEqual(book.builds, builds)
        XCTAssertEqual(store.reads, reads)
    }

    func testTheStoreTabOfAReopenedHubTakesItsListAndPageInOneUpdateAfterTheReadAhead() async throws {
        model.panelWillShow()
        try await wait("the store reads ahead", until: { model.storeAhead?.reads == 1 })
        model.arrange()
        model.endArranging()
        try await wait("the panel is home", until: { model.hubDock == .away })
        let store = try XCTUnwrap(model.storeAhead)
        try await wait("the store reads its shelves and pages ahead", until: { store.reads > 0 && store.kept("clock") != nil && store.kept("paste") != nil })
        model.arrange()
        XCTAssertTrue(model.hubStore === store)
        nonisolated(unsafe) var told: [String] = []
        func watch(_ name: String, _ read: @escaping @MainActor () -> Void) {
            withObservationTracking(read, onChange: { told.append(name) })
        }

        model.show(tab: .store)
        watch("store page") { _ = store.page; _ = store.shown; _ = store.about }
        watch("store list") { _ = store.cards; _ = store.offered; _ = store.sources }
        watch("hub") { _ = self.model.hub.items; _ = self.model.hub.store; _ = self.model.hub.pickedItem; _ = self.model.isStoreHeld }

        let picked = try XCTUnwrap(model.hub.picked)
        XCTAssertTrue(["clock", "paste"].contains(picked))
        XCTAssertEqual(store.page?.id, picked)
        XCTAssertFalse(model.isStoreHeld)
        let shown = await store.show(picked, search: nil)
        XCTAssertTrue(shown)
        XCTAssertEqual(told, [])
    }

    func testTheStoreTabHoldsItsListAndPageUntilThePageIsInHand() async throws {
        model.arrange()
        model.show(tab: .store)

        XCTAssertTrue(model.isStoreHeld)
        try await wait("the store shows its first page", until: { !model.isStoreHeld })
        XCTAssertEqual(model.hubStore?.page?.id, model.hub.picked)
        XCTAssertTrue(model.hub.store.contains { $0.id == model.hub.picked })
    }

    func testTheStoreTabOfAStoreWithNoSpotsShowsOnceItIsRead() async throws {
        try FileManager.default.removeItem(at: storeCopy)
        try FileManager.default.createDirectory(at: storeCopy, withIntermediateDirectories: true)
        try keepStore()
        model.arrange()
        model.show(tab: .store)

        try await wait("the store shows with nothing to pick", until: { !model.isStoreHeld })
        XCTAssertEqual(model.hubStore?.stores.map(\.state), [.empty])
    }

    func testASampleThatChangesTellsNoReaderOfTheHubList() async throws {
        let sample = storeCopy.appendingPathComponent("clock.spot/samples/1-late.frame")
        try FileManager.default.createDirectory(at: sample.deletingLastPathComponent(), withIntermediateDirectories: true)
        try "frame=\n\ntext=late\nclass=hidden card:flex\nvalue=Late\n".write(to: sample, atomically: true, encoding: .utf8)
        try await arrange()
        let store = try XCTUnwrap(model.hubStore)
        try await wait("the store lists its spots", until: { Set(listed) == ["clock", "paste"] })
        model.show(tab: .store)
        try await wait("the store tab lists its spots", until: { model.hub.items.contains { $0.id == "clock" } })
        let old = store.offered.first { $0.id == "clock" }?.samples
        nonisolated(unsafe) var tells = 0
        withObservationTracking({
            _ = model.hub.items
            _ = model.hub.groups
        }, onChange: { tells += 1 })
        try "frame=\n\ntext=late\nclass=hidden card:flex\nvalue=Later\n".write(to: sample, atomically: true, encoding: .utf8)

        await store.read()

        XCTAssertNotEqual(store.offered.first { $0.id == "clock" }?.samples, old)
        XCTAssertEqual(tells, 0)
        try await wait("the tile shows the new sample", until: { model.hub.tiles.flatMap(\.tiles).first { $0.id == "clock" }?.card == store.samples["clock"]?.card })
    }

    func testAStorePageSumsUpTheSpotAndNamesItsFacts() async throws {
        try await arrange()
        let store = try XCTUnwrap(model.hubStore)
        try await wait("the store lists its spots", until: { listed.count == 2 })

        _ = await store.show("clock", search: nil)

        let page = try XCTUnwrap(store.page)
        XCTAssertEqual(page.summary, "Tells the time")
        XCTAssertEqual(page.history.author, "@tester·mawz6b")
        XCTAssertNotNil(page.facts.date)
    }

    func testAnUnsignedSpotOpensNoSigningHistory() async throws {
        try await arrange()
        model.pick("alpha")
        try await wait("the about of alpha", until: { model.hubStore?.about?.id == "alpha" })

        model.showSignedHistory(of: try XCTUnwrap(model.hubStore?.about))

        XCTAssertNil(model.hub.session.signedPage)
    }

    func testTheOpenSigningHistoryKeepsItsPageWhenTheStoreLeavesItAndGoesAtItsClose() async throws {
        try await arrange()
        let store = try XCTUnwrap(model.hubStore)
        try await wait("the store lists its spots", until: { listed.count == 2 })
        _ = await store.show("clock", search: nil)
        let page = try XCTUnwrap(store.page)

        model.showSignedHistory(of: page)
        store.page = nil

        XCTAssertEqual(model.hub.session.signedPage, page)
        model.closeSignedHistory()
        XCTAssertNil(model.hub.session.signedPage)
    }

    func testAStorePageReadAheadShowsAtThePressThatPicksIt() async throws {
        try await arrange()
        let store = try XCTUnwrap(model.hubStore)
        try await wait("the store reads its pages ahead", until: { store.kept("clock") != nil && store.kept("paste") != nil })
        model.show(tab: .store)

        model.pick("paste")

        XCTAssertEqual(store.page?.id, "paste")
        XCTAssertEqual(store.page?.spot.name, "Paste")
    }

    func testAKeptStorePageGoesWhenItsSpotChanges() async throws {
        try await arrange()
        let store = try XCTUnwrap(model.hubStore)
        try await wait("the store reads its pages ahead", until: { store.kept("paste") != nil })

        try "#!/bin/sh\necho one\n".writeScript(to: storeCopy.appendingPathComponent("paste.spot/paste.sh"), toml: "title = 'Paste'\ndetail = 'Pastes again'")
        await store.read()

        try await wait("the store reads the changed page", until: { store.kept("paste") != nil && store.kept("paste")?.summary == "Pastes again" })
    }

    func testImportOfASpotFileOpensItsPageAndInstallsNothing() async throws {
        try await arrange()
        try await wait("the store lists its spots", until: { listed.count == 2 })
        let given = folder.appendingPathComponent("given", isDirectory: true)
        try "#!/bin/sh\necho one\n".writeScript(to: given.appendingPathComponent("tide.spot/tide.sh"), toml: "title = 'Tide'")
        let file = folder.appendingPathComponent("Tide.spot")
        try SpotPackage(paths: ["tide.spot"], in: given).zip(to: file)

        model.importSpots(from: file)

        try await wait("the page of tide", until: { model.hub.picked == "tide" && model.hubStore?.page?.id == "tide" })
        XCTAssertFalse(model.hasSpot("tide"))
    }

    func testImportAfterViewingAStoreRowOpensThePageOfItsSpot() async throws {
        try await arrange()
        try await wait("the store lists its spots", until: { listed.count == 2 })
        _ = await model.hubStore?.show("clock", search: nil)
        let given = folder.appendingPathComponent("given", isDirectory: true)
        try "#!/bin/sh\necho one\n".writeScript(to: given.appendingPathComponent("tide.spot/tide.sh"), toml: "title = 'Tide'")

        model.importSpots(from: given)

        try await wait("the page of tide", until: { model.hubStore?.page?.id == "tide" && !model.isStoreHeld })
    }

    func testImportOfAFolderOpensThePageOfItsSpotAndInstallsNothing() async throws {
        try await arrange()
        try await wait("the store lists its spots", until: { listed.count == 2 })
        let given = folder.appendingPathComponent("given", isDirectory: true)
        try "#!/bin/sh\necho one\n".writeScript(to: given.appendingPathComponent("tide.spot/tide.sh"), toml: "title = 'Tide'")

        model.importSpots(from: given)

        try await wait("the page of tide", until: { model.hub.picked == "tide" && model.hubStore?.page?.id == "tide" })
        XCTAssertFalse(model.hasSpot("tide"))
    }

    func testTheStoreGoesWhenArrangeEnds() async throws {
        try await arrange()
        try await wait("the store lists its spots", until: { !listed.isEmpty })

        model.endArranging(moving: false)

        XCTAssertNil(model.hubStore)
    }

    func testAStoreSpotInstalledFromItsPageInArrangeLandsFirstOnThePanel() async throws {
        try await arrange()
        let store = try XCTUnwrap(model.hubStore)
        try await wait("the store lists its spots", until: { listed.count == 2 })

        _ = await store.show("clock", search: nil)
        await store.installPage()

        try await wait("clock lands first on the panel", until: {
            model.visible.firstIndex { $0.id == "clock" }.map { model.placements[$0].cell } == PanelCell(row: 0, column: 0)
        })
    }

    func testSettingsOpensInManageOverArrange() async throws {
        _ = model.openSettings()

        XCTAssertEqual(model.arranging, .hub)
        XCTAssertEqual(model.hub.picked, "openspot:general")
    }

    func testAClickOnACardInArrangeOpensItsRowInManage() async throws {
        try await arrange()
        XCTAssertTrue(model.visible.contains { $0.id == "alpha" })

        model.tap("alpha")

        XCTAssertEqual(model.hub.picked, "alpha")
        XCTAssertEqual(model.arranging, .hub)
    }

    func testDiscoverListsTheSpotsOfTheStore() async throws {
        try await arrange()

        try await wait("Discover lists the store", until: { Set(model.hub.store.map(\.id)) == ["clock", "paste"] })
        XCTAssertEqual(model.hub.store.first { $0.id == "clock" }?.line, "Tells the time")
    }

    func testAStoreSpotOpensItsAboutPageAndGetPutsItFirstOnThePanel() async throws {
        try await arrange()
        try await wait("Discover lists the store", until: { !model.hub.store.isEmpty })

        model.openStorePage("clock")

        XCTAssertEqual(model.hub.picked, "clock")
        try await wait("the page of clock", until: { model.hubStore?.page?.id == "clock" })
        model.getPicked()
        try await wait("clock lands first on the panel", until: {
            model.visible.firstIndex { $0.id == "clock" }.map { model.placements[$0].cell } == PanelCell(row: 0, column: 0)
        })
    }

    func testTheMainButtonOfAStoreSpotIsGetThenItsInstallThenItsPlaceOnThePanel() async throws {
        try await arrange()
        try await wait("Discover lists the store", until: { !model.hub.store.isEmpty })
        model.openStorePage("clock")
        try await wait("the page of clock", until: { model.hubStore?.page?.id == "clock" })
        XCTAssertEqual(model.hub.pickedItem?.offer, .get)

        model.takeOffer()

        XCTAssertEqual(model.hub.pickedItem?.isOfferRunning, true)
        try await wait("clock is on the panel", until: { model.hub.pickedItem?.panelAct == .remove })
        XCTAssertEqual(model.hub.pickedItem?.offer, .openInSpots)
    }

    func testTheStorePageOfASpotYouHaveOpensItsOwnPageInTheHub() async throws {
        try await arrange()
        try await wait("Discover lists the store", until: { !model.hub.store.isEmpty })
        model.openStorePage("clock")
        try await wait("the page of clock", until: { model.hubStore?.page?.id == "clock" })
        model.takeOffer()
        try await wait("clock is yours", until: { model.hub.pickedItem?.offer == .openInSpots })
        XCTAssertEqual(model.hub.pickedItem?.offer?.title, "Open in Spots")

        model.takeOffer()

        XCTAssertEqual(model.hub.tab, .spots)
        XCTAssertEqual(model.hub.picked, "clock")
        XCTAssertEqual(model.hub.pickedItem?.isYours, true)
    }

    func testEachLineOfWhatAStoreSpotCanDoHasItsOwnSymbol() async throws {
        try await arrange()
        let store = try XCTUnwrap(model.hubStore)
        try await wait("the store lists its spots", until: { listed.count == 2 })

        _ = await store.show("clock", search: nil)

        let symbols = try XCTUnwrap(store.page).trust.map(\.symbol)
        XCTAssertFalse(symbols.isEmpty)
        XCTAssertEqual(Set(symbols).count, symbols.count)
    }

    func testARowThatOpensTheStoreLandsOnTheStoreTabAndTheHubStaysOpenWhenItsRunEnds() async throws {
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

        try await wait("the Store tab", until: { model.hub.tab == .store && model.isHubOpen })
        try await wait("the run ends", until: { model.closingPick == nil })
        XCTAssertEqual(model.arranging, .hub)
        XCTAssertEqual(model.hub.tab, .store)
    }

    func testShowStoreWithNoIdOrWordsOpensTheStoreTab() async throws {
        try await arrange()

        let opened = await model.showStore(nil, search: nil)

        XCTAssertTrue(opened)
        XCTAssertEqual(model.hub.tab, .store)
    }

    func testArrangingAfterTheStoreClosedOpensTheSpotsTab() async throws {
        try await arrange()
        _ = await model.showStore(nil, search: nil)
        model.endArranging(moving: false)

        model.arrange()

        XCTAssertTrue(model.isHubOpen)
        XCTAssertEqual(model.hub.tab, .spots)
    }

    func testShowStoreFromThePanelLandsOnTheStoreInItsPressAndReadsNothingAgain() async throws {
        model.panelWillShow()
        try await wait("the store reads ahead", until: { model.storeAhead?.reads == 1 })
        let store = try XCTUnwrap(model.storeAhead)

        let opened = await model.showStore(nil, search: nil)

        XCTAssertTrue(opened)
        XCTAssertEqual(model.hub.tab, .store)
        XCTAssertEqual(store.reads, 1)
    }

    func testShowStoreFromThePanelLandsOnTheStoreInItsPressBeforeItsFirstReadAndListsItOnceTheReadEnds() async throws {
        XCTAssertNil(model.storeAhead)

        let opened = await model.showStore(nil, search: nil)

        XCTAssertTrue(opened)
        XCTAssertEqual(model.hub.tab, .store)
        XCTAssertEqual(model.hub.listStart, .top)
        let store = try XCTUnwrap(model.hubStore)
        XCTAssertEqual(store.reads, 0)
        let goes = model.hub.listGoes
        try await wait("the store tab lists its spots", until: { Set(model.hub.items.map(\.id)) == ["clock", "paste"] })
        XCTAssertEqual(model.hub.tab, .store)
        XCTAssertEqual(model.hub.listGoes, goes)
    }

    func testShowStoreWithNoIdOrWordsShowsTheStoreAsAGrid() async throws {
        try await arrange()

        _ = await model.showStore(nil, search: nil)

        XCTAssertEqual(model.hub.shownLayout, .icon)
    }

    func testShowStoreWithNoIdOrWordsStartsTheGridAtTheTopAndPicksTheFirstSpotYouLack() async throws {
        try await arrange()

        _ = await model.showStore(nil, search: nil)

        XCTAssertEqual(model.hub.listStart, .top)
        XCTAssertEqual(model.hub.picked, model.hub.store.first { !$0.isInstalled }?.id)
    }

    func testShowStoreOpensTheSpotInDiscover() async throws {
        try await arrange()

        let opened = await model.showStore("clock", search: nil)

        XCTAssertTrue(opened)
        XCTAssertEqual(model.hub.picked, "clock")
    }

    func testShowStoreWithWordsPutsThemInTheSearchOfManage() async throws {
        try await arrange()

        let opened = await model.showStore(nil, search: "clock")

        XCTAssertTrue(opened)
        XCTAssertEqual(model.hub.query, "clock")
    }

    func testShowInStoreOpensTheAboutOfYourSpotUnderItsSettings() async throws {
        try await arrange()
        try await wait("the store lists its spots", until: { !listed.isEmpty })
        model.openPage(ofSpot: "alpha")

        model.openStorePage("alpha")

        XCTAssertEqual(model.settingsBook.page, .spotOf("alpha"))
        try await wait("the about of alpha", until: { model.hubStore?.about?.id == "alpha" })
    }

    func testTheHubStaysOpenWithItsPageWhileSystemSettingsIsInFront() async throws {
        try await arrange()
        model.openPage(ofSpot: "alpha")

        model.frontAppChanged(to: SpotsModel.settingsApp)

        XCTAssertEqual(host.dismissals, 0)
        XCTAssertEqual(model.arranging, .hub)
        XCTAssertEqual(model.hub.picked, "alpha")
    }
}
