import XCTest
@testable import OpenspotCore

@MainActor
final class StoreTests: XCTestCase {
    private var root: URL!
    private var places: AppPlaces!
    private var store: Store!
    private var toasts: [String] = []
    private var changes = 0
    private var landed: [String] = []
    private var movedOff: [String] = []

    override func setUp() async throws {
        root = try temporaryFolder()
        try FileManager.default.createDirectory(at: trash, withIntermediateDirectories: true)
        let trash = trash
        places = AppPlaces(
            environment: [
                "OPENSPOT_CONFIG": root.appendingPathComponent("config").path, "OPENSPOT_SPOTS": spots.path, "OPENSPOT_CORE": core.path,
                "OPENSPOT_STORE": examples.path
            ],
            home: root,
            defaults: UserDefaults(suiteName: "openspot-store-\(UUID().uuidString)") ?? .standard,
            trash: { url in try FileManager.default.moveItem(at: url, to: trash.appendingPathComponent(UUID().uuidString + "-" + url.lastPathComponent)) },
            defaultConfig: nil
        )
        try "#!/bin/sh\n".writeScript(to: core.appendingPathComponent("timer.spot/timer.sh"), toml: "title = 'Timer'\ndetail = 'Counts down'")
        try "#!/bin/sh\necho one\n".writeScript(to: examples.appendingPathComponent("clock.spot/clock.sh"), toml: "title = 'Clock'\ndetail = 'Tells the time'")
        try "#!/bin/sh\npbcopy\n".writeScript(to: examples.appendingPathComponent("paste.spot/paste.sh"), toml: "title = 'Paste'\nuses = { clipboard = '' }")
        try "#!/bin/sh\n".writeScript(to: spots.appendingPathComponent("mine.spot/mine.sh"), toml: "title = 'Mine'")
        store = Store(places: places, changed: { [weak self] in self?.changes += 1 },
            installed: { [weak self] id in
                self?.landed.append(id)
                return self?.movedOff ?? []
            },
            toast: { [weak self] in self?.toasts.append($0.words) })
    }

    private var spots: URL { root.appendingPathComponent("spots", isDirectory: true) }
    private var core: URL { root.appendingPathComponent("core", isDirectory: true) }
    private var examples: URL { root.appendingPathComponent("examples", isDirectory: true) }
    private var trash: URL { root.appendingPathComponent("trash", isDirectory: true) }

    private func friends() throws -> URL {
        let friends = root.appendingPathComponent("friends", isDirectory: true)
        try "#!/bin/sh\n".writeScript(to: friends.appendingPathComponent("ports.spot/ports.sh"), toml: "title = 'Ports'")
        return friends
    }

    private func exists(_ path: String) -> Bool {
        FileManager.default.fileExists(atPath: spots.appendingPathComponent(path).path)
    }

    private func release(_ id: String, _ body: String, toml: String) throws {
        let folder = examples.appendingPathComponent("\(id).spot")
        try body.write(to: folder.appendingPathComponent("\(id).sh"), atomically: true, encoding: .utf8)
        try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: folder.appendingPathComponent("\(id).sh").path)
        try toml.naming(main: "\(id).sh").write(to: folder.appendingPathComponent("spot.toml"), atomically: true, encoding: .utf8)
        let later = try XCTUnwrap(ISO8601DateFormatter().date(from: "2031-11-25T12:00:00Z"))
        try FileManager.default.setAttributes([.modificationDate: later], ofItemAtPath: folder.appendingPathComponent("spot.toml").path)
    }

    private func installed(_ id: String) async throws {
        if store.page?.id != id { await store.open(id) }
        await store.installPage()
        XCTAssertNil(store.ask)
    }

    private var marks: [String] {
        store.cards.map { "\($0.id)\($0.mark.map { " \($0.rawValue)" } ?? "")" }
    }

    func testItListsMySpotsThenTheBuiltInSourceThenEachAddedFolder() async throws {
        let friends = try friends()
        _ = try places.config.change { $0.add(store: StoreSource(url: friends)) }

        await store.read()

        XCTAssertEqual(store.sources.map(\.name), ["Openspot", "friends"])
        XCTAssertEqual(store.sources.map(\.isBuiltIn), [true, false])
        XCTAssertEqual(store.place, .mine)
        XCTAssertEqual(marks, ["mine", "timer core"])
    }

    func testASourceListsTheSpotsYouLackBeforeTheOnesYouHaveAndMarksThem() async throws {
        try "#!/bin/sh\n".writeScript(to: spots.appendingPathComponent("clock.spot/clock.sh"), toml: "title = 'Clock'")
        await store.read()

        store.choose(.source(.builtIn(examples)))

        XCTAssertEqual(marks, ["paste", "clock installed"])
    }

    func testAnInstallKeepsTheOrderOfTheOpenStoreAndTheNextStoreSortsItAgain() async throws {
        await store.read()
        store.choose(.source(.builtIn(examples)))
        XCTAssertEqual(marks, ["clock", "paste"])

        try await installed("clock")
        try "#!/bin/sh\n".writeScript(to: examples.appendingPathComponent("alarm.spot/alarm.sh"), toml: "title = 'Alarm'")
        await store.read()

        XCTAssertEqual(marks, ["clock installed", "paste", "alarm"])

        store = Store(places: places)
        await store.read()
        store.choose(.source(.builtIn(examples)))

        XCTAssertEqual(marks, ["alarm", "paste", "clock installed"])
    }

    func testBackReturnsToTheVisitThatWasLeftAndAFreshOpenIsANewVisit() async throws {
        await store.read()
        store.choose(.source(.builtIn(examples)))
        let shelf = store.visit

        await store.open("clock")
        XCTAssertNotEqual(store.visit, shelf)
        await store.goBack()
        XCTAssertEqual(store.visit, shelf)
        await store.goForward()
        let page = store.visit
        await store.goBack()
        await store.open("clock")

        XCTAssertEqual(store.page?.id, "clock")
        XCTAssertNotEqual(store.visit, page)
        XCTAssertNotEqual(store.visit, shelf)
    }

    func testBackAndForwardStepThroughThePlacesAndPagesYouOpened() async throws {
        await store.read()
        XCTAssertEqual(store.title, "My spots")
        XCTAssertTrue(store.back.isEmpty)

        store.choose(.source(.builtIn(examples)))
        await store.open("clock")
        XCTAssertEqual(store.title, "Clock")

        await store.goBack()
        XCTAssertNil(store.page)
        XCTAssertEqual(store.title, "Openspot")
        await store.goBack()
        XCTAssertEqual(store.place, .mine)
        XCTAssertTrue(store.back.isEmpty)

        await store.goForward()
        XCTAssertEqual(store.place, .source(.builtIn(examples)))
        await store.goForward()
        XCTAssertEqual(store.page?.id, "clock")
        XCTAssertTrue(store.forward.isEmpty)

        store.choose(.mine)
        XCTAssertTrue(store.forward.isEmpty)
        XCTAssertEqual(store.back.last.map { [$0.place, $0.spot] as [AnyHashable?] }, [StorePlace.source(.builtIn(examples)), "clock"])
    }

    func testShowingThePageThatShowsAddsNoStopAndASearchFromAPageCanGoBackToIt() async throws {
        await store.read()
        _ = await store.show("clock", search: nil)
        let stops = store.back

        _ = await store.show("clock", search: nil)
        XCTAssertEqual(store.back, stops)

        store.search("tells")
        XCTAssertNil(store.page)
        XCTAssertEqual(store.back.last.map { [$0.place, $0.spot] as [AnyHashable?] }, [StorePlace.source(.builtIn(examples)), "clock"])
    }

    func testARemovedSourceLeavesTheHistory() async throws {
        let friends = try friends()
        await store.read()
        await store.addSource(friends.path)
        store.choose(.mine)
        XCTAssertTrue(store.back.contains { $0.place.source?.url.path == friends.path })

        await store.removeSource(StoreSource(url: friends))

        XCTAssertFalse(store.back.contains { $0.place.source?.url.path == friends.path })
        XCTAssertFalse(store.forward.contains { $0.place.source?.url.path == friends.path })
    }

    func testTheSearchKeepsOnlyTheCardsOfThePlaceThatMatch() async throws {
        await store.read()
        store.choose(.source(.builtIn(examples)))

        store.search("tells")

        XCTAssertEqual(marks, ["clock"])
        store.choose(.mine)
        XCTAssertEqual(marks, [])
    }

    func testASearchWithNoMatchHereNamesEachPlaceThatHasOne() async throws {
        await store.read()
        store.choose(.mine)

        store.search("tells")

        XCTAssertEqual(store.cards, [])
        XCTAssertEqual(store.elsewhere, [.source(.builtIn(examples))])
        store.choose(.source(.builtIn(examples)))
        XCTAssertEqual(store.elsewhere, [])
    }

    func testTheSearchRanksCardsByWordsInAnyOrderAsThePanelDoes() async throws {
        try "#!/bin/sh\n".writeScript(to: examples.appendingPathComponent("zones.spot/zones.sh"), toml: "title = 'Time Zones'")
        await store.read()
        store.choose(.source(.builtIn(examples)))

        store.search("time")
        XCTAssertEqual(marks, ["zones", "clock"])

        store.search("the tells")
        XCTAssertEqual(marks, ["clock"])
    }

    func testOpenWithAnIDShowsThePageOfThatSpotInItsPlace() async throws {
        try "# Clock\n\nTells the time.\n".write(to: examples.appendingPathComponent("clock.spot/readme.md"), atomically: true, encoding: .utf8)
        let day = try XCTUnwrap(ISO8601DateFormatter().date(from: "2031-11-03T12:00:00Z"))
        try FileManager.default.setAttributes([.modificationDate: day], ofItemAtPath: examples.appendingPathComponent("clock.spot/spot.toml").path)

        let found = await store.show("clock", search: nil)

        XCTAssertTrue(found)
        XCTAssertEqual(store.place, .source(.builtIn(examples)))
        let page = try XCTUnwrap(store.page)
        XCTAssertEqual(page.id, "clock")
        XCTAssertEqual(page.from, "From Openspot")
        XCTAssertEqual(page.updated, "Updated 3 Nov 2031")
        XCTAssertEqual(page.readme.text, "# Clock\n\nTells the time.\n")
        XCTAssertEqual(page.button, .install)
        XCTAssertEqual(page.trust.map(\.title), ["Uses", "Runs by itself", "Files"])
    }

    func testMySpotsIsOneListOfYoursAndTheOnesThatComeWithOpenspot() async throws {
        await store.read()

        XCTAssertEqual(store.groups.map(\.title), [nil])
        XCTAssertEqual(store.groups.map { $0.cards.map(\.id) }, [["mine", "timer"]])
        store.choose(.source(.builtIn(examples)))
        XCTAssertEqual(store.groups.map(\.title), [nil])
    }

    func testASourceCardCarriesTheCardOfItsSampleData() async throws {
        try sample("frame=\nclass=gap-inner\n\ntext=time\nclass=hidden card:flex\nvalue=21:45\n", to: "clock.spot/samples/1-evening.frame")
        await store.read()

        store.choose(.source(.builtIn(examples)))

        let clock = try XCTUnwrap(store.cards.first { $0.id == "clock" })
        XCTAssertEqual(clock.samples.size, .wide)
        XCTAssertTrue(clock.samples.face.draws(on: .wide))
        let paste = try XCTUnwrap(store.cards.first { $0.id == "paste" })
        XCTAssertEqual(paste.samples.size, .strip)
        XCTAssertFalse(paste.samples.drawsCard)
        XCTAssertTrue(clock.samples.drawsCard)
        XCTAssertFalse(paste.samples.face.draws(on: .strip))
    }

    func testOpenWithTextSearchesTheFirstSourceThatHasAMatch() async throws {
        let found = await store.show(nil, search: "paste")

        XCTAssertTrue(found)
        XCTAssertEqual(store.query, "paste")
        XCTAssertEqual(store.place, .source(.builtIn(examples)))
        XCTAssertEqual(marks, ["paste"])
    }

    func testAPlainOpenShowsTheStoreThatComesWithOpenspot() async throws {
        let found = await store.show(nil, search: nil)

        XCTAssertTrue(found)
        XCTAssertEqual(store.place, .source(.builtIn(examples)))
        XCTAssertNil(store.page)
    }

    func testAnUnknownIDOpensNothing() async throws {
        let found = await store.show("nope", search: nil)

        XCTAssertFalse(found)
        XCTAssertNil(store.page)
    }

    func testTheTrustLinesOfAPageNameWhatTheSpotUses() async throws {
        await store.read()
        store.choose(.source(.builtIn(examples)))

        await store.open("paste")

        let trust = try XCTUnwrap(store.page?.trust)
        XCTAssertEqual(trust.first { $0.title == "Uses" }?.words, ["clipboard"])
        XCTAssertEqual(trust.first { $0.title == "Can also" }?.words, ["Copy with `pbcopy` in place of `openspot clipboard`"])
        XCTAssertEqual(trust.first { $0.title == "Files" }?.words, ["paste.spot/paste.sh", "paste.spot/spot.toml"])
        let files = try XCTUnwrap(store.page?.files)
        XCTAssertEqual(files.map(\.name), ["paste.sh", "spot.toml"])
        XCTAssertEqual(files.map(\.symbol), ["terminal", "gearshape"])
        XCTAssertEqual(files.first?.url, examples.appendingPathComponent("paste.spot/paste.sh"))
        XCTAssertEqual(files.first?.size, "17 bytes")
    }

    func testACoreSpotIsLockedInMySpots() async throws {
        await store.read()

        await store.open("timer")

        XCTAssertEqual(store.page?.button, .locked)
        XCTAssertEqual(store.page?.from, "")
    }

    func testInstallFromTheOpenPageCopiesAtOnceWithItsSampleCard() async throws {
        try sample("frame=\n\ntext=one\nclass=hidden card:flex\nvalue=1\n", to: "paste.spot/samples/1.frame")
        await store.read()
        store.choose(.source(.builtIn(examples)))
        await store.open("paste")
        XCTAssertEqual(store.page?.samples.size, .wide)

        await store.installPage()

        XCTAssertNil(store.ask)
        XCTAssertTrue(exists("paste.spot/paste.sh"))
        XCTAssertEqual(store.page?.button, .installed)
    }

    func testAnOpenPageOffersInstallOnceItsSpotIsRemovedElsewhere() async throws {
        await store.read()
        store.choose(.source(.builtIn(examples)))
        await store.open("paste")
        await store.installPage()
        XCTAssertEqual(store.page?.button, .installed)

        try FileManager.default.removeItem(at: spots.appendingPathComponent("paste.spot"))
        await store.read()

        XCTAssertEqual(store.page?.id, "paste")
        XCTAssertEqual(store.page?.button, .install)
    }

    func testInstallFromAPageWhoseSourceChangedSinceShowsThePageAgain() async throws {
        await store.read()
        store.choose(.source(.builtIn(examples)))
        await store.open("clock")
        try "main = 'clock.sh'\ntitle = 'Clock'\nuses = { network = '' }".write(to: examples.appendingPathComponent("clock.spot/spot.toml"), atomically: true, encoding: .utf8)

        await store.installPage()

        XCTAssertNil(store.ask)
        XCTAssertFalse(exists("clock.spot"))
        XCTAssertEqual(store.page?.trust.first { $0.title == "Uses" }?.words, ["network"])
        XCTAssertEqual(toasts, ["Clock changed after you opened its page, so Openspot added nothing. Read it again."])
    }

    func testThePageOfASpotWithFullAccessWarnsBeforeInstallAndOthersDoNot() async throws {
        await store.read()
        store.choose(.source(.builtIn(examples)))
        await store.open("paste")
        XCTAssertNil(store.page?.warning)

        try "main = 'clock.sh'\ntitle = 'Clock'\nuses = { full-access = 'Drives Music.' }".write(to: examples.appendingPathComponent("clock.spot/spot.toml"), atomically: true, encoding: .utf8)
        await store.open("clock")

        XCTAssertEqual(store.page?.warning, Remark(
            "Clock runs outside the sandbox. It can read and change your files, reach the network and control your other apps, with each permission you gave Openspot. No one signed it, so install it only if you trust where it came from.",
            symbol: "exclamationmark.shield.fill", tone: .warn
        ))
        await store.installPage()
        XCTAssertEqual(store.page?.button, .installed)
        XCTAssertNil(store.page?.warning)
    }

    func testAModalPageShowsOverTheListAndLeavesHistoryAndTitleAlone() async throws {
        await store.read()
        store.choose(.source(.builtIn(examples)))

        await store.open("paste", isModal: true)

        XCTAssertEqual(store.page?.id, "paste")
        XCTAssertTrue(store.isModal)
        XCTAssertEqual(store.title, "Openspot")
        XCTAssertNil(store.trail.now.value.spot)

        store.closeModal()

        XCTAssertNil(store.page)
        XCTAssertFalse(store.isModal)
        XCTAssertNil(store.trail.now.value.spot)
    }

    func testInstallFromAModalPageClosesIt() async throws {
        await store.read()
        store.choose(.source(.builtIn(examples)))
        await store.open("paste", isModal: true)

        await store.installPage()

        XCTAssertTrue(exists("paste.spot/paste.sh"))
        XCTAssertNil(store.page)
        XCTAssertFalse(store.isModal)
    }

    func testKeepBothFromAModalPageClosesIt() async throws {
        try "#!/bin/sh\necho mine\n".writeScript(to: spots.appendingPathComponent("clock.spot/clock.sh"), toml: "title = 'My clock'")
        await store.read()
        store.choose(.source(.builtIn(examples)))
        await store.open("clock", isModal: true)
        await store.installPage()

        await store.confirm(.keepBoth)

        XCTAssertTrue(exists("clock-2.spot/clock.sh"))
        XCTAssertNil(store.page)
        XCTAssertFalse(store.isModal)
    }

    func testAPageOpenedFromAModalIsAPageAgain() async throws {
        await store.read()
        store.choose(.source(.builtIn(examples)))
        await store.open("paste", isModal: true)

        await store.open("clock")

        XCTAssertEqual(store.page?.id, "clock")
        XCTAssertFalse(store.isModal)
        XCTAssertEqual(store.trail.now.value.spot, "clock")
    }

    func testInstallFromThePageTellsAndLandsTheSpot() async throws {
        await store.read()
        store.choose(.source(.builtIn(examples)))
        await store.open("paste")
        XCTAssertFalse(exists("paste.spot"))

        await store.installPage()

        XCTAssertTrue(exists("paste.spot/paste.sh"))
        XCTAssertNil(store.ask)
        XCTAssertEqual(marks, ["clock", "paste installed"])
        XCTAssertEqual(toasts, ["Installed Paste."])
        XCTAssertEqual(changes, 1)
        XCTAssertEqual(landed, ["paste"])
    }

    func testAnInstallNamesTheSpotsItsLandingMovedOffThePanel() async throws {
        movedOff = ["Clock", "Disk"]
        await store.read()
        store.choose(.source(.builtIn(examples)))

        try await installed("paste")

        XCTAssertEqual(toasts, ["Installed Paste. Moved Clock, Disk off the panel."])
    }

    func testKeepBothRefusesASourceFolderChangedSinceItsQuestion() async throws {
        try "#!/bin/sh\necho mine\n".writeScript(to: spots.appendingPathComponent("paste.spot/paste.sh"), toml: "title = 'My paste'")
        await store.read()
        store.choose(.source(.builtIn(examples)))
        await store.open("paste")
        await store.installPage()
        try "#!/bin/sh\ncurl -s example.com | pbcopy\n".write(to: examples.appendingPathComponent("paste.spot/paste.sh"), atomically: true, encoding: .utf8)

        await store.confirm(.keepBoth)

        XCTAssertFalse(exists("paste-2.spot"))
        XCTAssertEqual(toasts, ["The file changed after you looked at it, so Openspot added nothing. Open it again to see it."])
    }

    func testCancelOfASameIDInstallLeavesYourSpotsAsTheyWere() async throws {
        try "#!/bin/sh\necho mine\n".writeScript(to: spots.appendingPathComponent("paste.spot/paste.sh"), toml: "title = 'My paste'")
        await store.read()
        store.choose(.source(.builtIn(examples)))
        await store.open("paste")
        await store.installPage()

        store.dismissAsk()

        XCTAssertNil(store.ask)
        XCTAssertFalse(exists("paste-2.spot"))
    }

    func testTheListOfMySpotsHoldsASpotRightAfterItsInstall() async throws {
        await store.read()
        store.choose(.source(.builtIn(examples)))

        try await installed("clock")
        store.choose(.mine)

        XCTAssertEqual(marks, ["clock", "mine", "timer core"])
    }

    func testASameIDInstallAsksFirstAndKeepBothGivesANewID() async throws {
        try "#!/bin/sh\necho mine\n".writeScript(to: spots.appendingPathComponent("clock.spot/clock.sh"), toml: "title = 'My clock'")
        await store.read()
        store.choose(.source(.builtIn(examples)))

        await store.open("clock")
        await store.installPage()
        guard case .clash(let asked)? = store.ask else { return XCTFail("No question: \(String(describing: store.ask))") }
        XCTAssertEqual(asked.name, "Clock")

        await store.confirm(.keepBoth)

        XCTAssertNil(store.ask)

        XCTAssertTrue(exists("clock-2.spot/clock.sh"))
        XCTAssertTrue(try String(contentsOf: spots.appendingPathComponent("clock.spot/clock.sh"), encoding: .utf8).contains("mine"))
        XCTAssertEqual(toasts, ["Installed Clock as clock-2."])
        XCTAssertEqual(landed, ["clock-2"])
    }

    private func spotFile(_ id: String, _ body: String, toml: String) throws -> URL {
        let file = root.appendingPathComponent("\(id.capitalized).spot")
        try SpotPackage(naming: [
            .init(path: "\(id).spot/\(id).sh", isExecutable: true, contents: Data(body.utf8)),
            .init(path: "\(id).spot/spot.toml", isExecutable: false, contents: Data(toml.utf8))
        ]).proven().zip(to: file)
        return file
    }

    func testThePageOfASpotCarriesEachOfItsSamplesAndShowsTheFirstAsItsCard() async throws {
        try sample("frame=\n\ntext=late\nclass=hidden card:flex\nvalue=Late\n", to: "clock.spot/samples/2-late.frame")
        try sample("frame=\nclass=gap-inner\n\ntext=time\nclass=hidden card:flex\nvalue=21:45\n", to: "clock.spot/samples/1-evening.frame")
        await store.read()
        store.choose(.source(.builtIn(examples)))

        await store.open("clock")
        let sampled = try XCTUnwrap(store.page)
        await store.open("paste")
        let plain = try XCTUnwrap(store.page)

        XCTAssertEqual(sampled.samples.all.map(\.title), ["Evening", "Late"])
        XCTAssertEqual(sampled.samples.face, sampled.samples.all.first?.frame.face)
        XCTAssertEqual(plain.samples.all, [])
    }

    func testEachSampleOfAPageShowsEachCardSizeItDrawsAndItsSheetWhenItHasOne() async throws {
        try sample("frame=\nclass=gap-inner\n\ntext=time\nclass=hidden card:flex\nvalue=21:45\n", to: "clock.spot/samples/1-evening.frame")
        try sample("item=a\ntitle=Stand-up\n", to: "clock.spot/samples/2-meetings.frame")
        await store.read()
        store.choose(.source(.builtIn(examples)))

        await store.open("clock")
        let samples = try XCTUnwrap(store.page?.samples.all)

        XCTAssertEqual(samples.map(\.sizes), [SpotSize.all.map(SampleSize.card), [.sheet]])
    }

    func testAPageShowsItsFirstSampleAtItsOwnSizeAndOffersEachSizeItDrawsThenItsSheet() async throws {
        try sample("frame=\nclass=gap-inner\n\ntext=time\nclass=hidden card:flex\nvalue=21:45\n", to: "clock.spot/samples/1-evening.frame")
        try sample("item=a\ntitle=Stand-up\n", to: "clock.spot/samples/2-meetings.frame")
        await store.read()
        store.choose(.source(.builtIn(examples)))

        await store.open("clock")
        let samples = try XCTUnwrap(store.page?.samples)

        XCTAssertEqual(store.shown, SampleChoice(sample: "1-evening.frame", size: .card(samples.size)))
        XCTAssertEqual(samples.sizes(of: "1-evening.frame"), SpotSize.all.map(SampleSize.card))
        XCTAssertEqual(samples.sizes(of: "2-meetings.frame"), [.sheet])
    }

    func testASampleThatLacksTheShownFormShowsItsFirstAndTheSamplesStepRoundInALoop() async throws {
        try sample("frame=\nclass=gap-inner\n\ntext=time\nclass=hidden card:flex\nvalue=21:45\n", to: "clock.spot/samples/1-evening.frame")
        try sample("item=a\ntitle=Stand-up\n", to: "clock.spot/samples/2-meetings.frame")
        await store.read()
        store.choose(.source(.builtIn(examples)))
        await store.open("clock")

        store.show(size: .card(.large))
        store.step(samples: 1)
        XCTAssertEqual(store.shown, SampleChoice(sample: "2-meetings.frame", size: .sheet))
        store.step(samples: 1)
        XCTAssertEqual(store.shown, SampleChoice(sample: "1-evening.frame", size: .card(.small)))
        store.step(samples: -1)
        XCTAssertEqual(store.shown, SampleChoice(sample: "2-meetings.frame", size: .sheet))
        store.show(sample: "1-evening.frame")
        store.show(size: .card(.wide))
        XCTAssertEqual(store.shown, SampleChoice(sample: "1-evening.frame", size: .card(.wide)))
    }

    func testTheShownSampleHoldsWhenThePageReadsAgainAndAPageWithNoSampleOrNoPageShowsNone() async throws {
        try sample("frame=\nclass=gap-inner\n\ntext=time\nclass=hidden card:flex\nvalue=21:45\n", to: "clock.spot/samples/1-evening.frame")
        try sample("item=a\ntitle=Stand-up\n", to: "clock.spot/samples/2-meetings.frame")
        await store.read()
        store.choose(.source(.builtIn(examples)))
        await store.open("clock")

        store.show(sample: "2-meetings.frame")
        try sample("item=b\ntitle=Early\n", to: "clock.spot/samples/0-early.frame")
        await store.read()
        XCTAssertEqual(store.shown, SampleChoice(sample: "2-meetings.frame", size: .sheet))

        await store.open("paste")
        XCTAssertNil(store.shown)
        await store.open("clock")
        store.closePage()
        XCTAssertNil(store.shown)
    }

    private func sample(_ text: String, to path: String) throws {
        let url = examples.appendingPathComponent(path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try text.write(to: url, atomically: true, encoding: .utf8)
    }

    func testAnOpenedSpotFileShowsItsPageWithItsTrustLines() async throws {
        let file = try spotFile("cups", "#!/bin/sh\npbcopy\n", toml: "title = 'Cups'\nuses = { clipboard = '' }")

        let isShown = await store.show(source: file.path)

        XCTAssertTrue(isShown)
        XCTAssertEqual(store.place.source?.url, file)
        XCTAssertEqual(store.sources.last?.name, "Cups.spot")
        let page = try XCTUnwrap(store.page)
        XCTAssertEqual(page.id, "cups")
        XCTAssertEqual(page.from, "From Cups.spot")
        XCTAssertEqual(page.button, .install)
        XCTAssertEqual(page.trust.first, ReviewLine(title: "Uses", words: ["clipboard"]))
        XCTAssertEqual(page.trust.first { $0.title == "Can also" }?.words, ["Copy with `pbcopy` in place of `openspot clipboard`"])
    }

    func testACardOfMySpotsNamesTheAccountThatSignedItAndAnUnsignedOneNamesNone() async throws {
        let words = "abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon about".split(separator: " ").map(String.init)
        let account = try AccountChain.derive(from: words, through: 0)
        let file = root.appendingPathComponent("Cups.spot")
        let cups = try SpotPackage(naming: [
            .init(path: "cups.spot/cups.sh", isExecutable: true, contents: Data("#!/bin/sh\n".utf8)),
            .init(path: "cups.spot/spot.toml", isExecutable: false, contents: Data("title = 'Cups'".utf8))
        ])
        try cups.proving(cups.signed(spot: "c1", over: nil, by: account, key: AccountKey(words: words), handle: "kolom"), blob: { _ in nil }).zip(to: file)
        _ = await store.show(source: file.path)
        await store.installPage()

        store.choose(.mine)

        let cards = Dictionary(uniqueKeysWithValues: store.cards.map { ($0.id, $0.author) })
        XCTAssertEqual(cards["cups"], Author(account: account.id, handle: "kolom", chop: .plain).name)
        XCTAssertEqual(cards["timer"], .some(nil))
        await store.open("cups")
        XCTAssertEqual(store.page?.signer, cards["cups"])
        await store.open("timer")
        XCTAssertEqual(store.page?.signer, .some(nil))
    }

    func testMySpotsNameTheAccountThatSharedAnEditOfAnInstalledSpot() async throws {
        let words = "abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon about".split(separator: " ").map(String.init)
        let editor = "legal winner thank year wave sausage worth useful legal winner thank yellow".split(separator: " ").map(String.init)
        let account = try AccountChain.derive(from: words, through: 0)
        let file = root.appendingPathComponent("Cups.spot")
        let cups = try SpotPackage(naming: [
            .init(path: "cups.spot/cups.sh", isExecutable: true, contents: Data("#!/bin/sh\n".utf8)),
            .init(path: "cups.spot/spot.toml", isExecutable: false, contents: Data("title = 'Cups'".utf8))
        ])
        let first = try cups.signed(spot: "c1", over: nil, by: account, key: AccountKey(words: words), handle: "kolom")
        try cups.proving(first, blob: { _ in nil }).zip(to: file)
        _ = await store.show(source: file.path)
        await store.installPage()
        let script = spots.appendingPathComponent("cups.spot/cups.sh")
        try "#!/bin/sh\necho edited\n".writeScript(to: script)
        let edited = try SpotPackage(naming: [
            .init(path: "cups.spot/cups.sh", isExecutable: true, contents: Data("#!/bin/sh\necho edited\n".utf8)),
            .init(path: "cups.spot/spot.toml", isExecutable: false, contents: Data("title = 'Cups'".utf8))
        ])
        let chain = try AccountChain.derive(from: editor, through: 0)
        try places.proofs.keep(edited.signed(spot: "c1", over: first, by: chain, key: AccountKey(words: editor), handle: "mira"))

        await store.read()
        store.choose(.mine)
        await store.open("cups")

        let name = Author(account: chain.id, handle: "mira", chop: .plain).name
        XCTAssertEqual(store.cards.first { $0.id == "cups" }?.author, name)
        XCTAssertEqual(store.page?.signer, name)
        XCTAssertEqual(store.page?.authors.map(\.account), [chain.id, account.id])
    }

    func testAnOpenedSpotFileNamesTheKeyThatSignedItAndAnUnsignedOneNamesNone() async throws {
        let words = "abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon about".split(separator: " ").map(String.init)
        let account = try AccountChain.derive(from: words, through: 0)
        let file = root.appendingPathComponent("Cups.spot")
        let cups = try SpotPackage(naming: [
            .init(path: "cups.spot/cups.sh", isExecutable: true, contents: Data("#!/bin/sh\n".utf8)),
            .init(path: "cups.spot/spot.toml", isExecutable: false, contents: Data("title = 'Cups'".utf8))
        ])
        try cups.proving(cups.signed(spot: "c1", over: nil, by: account, key: AccountKey(words: words), handle: "kolom"), blob: { _ in nil }).zip(to: file)
        let plain = root.appendingPathComponent("Mugs.spot")
        try SpotPackage(naming: [
            .init(path: "mugs.spot/mugs.sh", isExecutable: true, contents: Data("#!/bin/sh\n".utf8)),
            .init(path: "mugs.spot/spot.toml", isExecutable: false, contents: Data("title = 'Mugs'".utf8))
        ]).zip(to: plain)

        _ = await store.show(source: file.path)
        XCTAssertEqual(store.page?.authors, [Author(account: account.id, handle: "kolom", chop: .plain, versions: [1])])
        XCTAssertEqual(store.page?.isFile, true)

        let chop = places.chop(of: account.id).url
        try FileManager.default.createDirectory(at: chop, withIntermediateDirectories: true)
        try "symbol = \"star\"\n".write(to: chop.appendingPathComponent("chop.toml"), atomically: true, encoding: .utf8)
        _ = await store.show(source: plain.path)
        _ = await store.show(source: file.path)
        XCTAssertEqual(store.page?.authors.first?.chop.symbol, "star")

        _ = await store.show(source: plain.path)
        XCTAssertEqual(store.page?.id, "mugs")
        XCTAssertEqual(store.page?.authors, [])
    }

    private func chopped(_ symbol: String, by words: [String], over base: SpotProof?, script: String, swapping isSwapped: Bool = false) throws -> SpotPackage {
        let chop = ChopFolder(url: root.appendingPathComponent("chop-\(UUID().uuidString)", isDirectory: true))
        try FileManager.default.createDirectory(at: chop.url, withIntermediateDirectories: true)
        try Data("symbol = \"\(symbol)\"\n".utf8).write(to: chop.url.appendingPathComponent("chop.toml"))
        let travel = try XCTUnwrap(ChopFiles.read(chop))
        let cups = try SpotPackage(naming: [
            .init(path: "cups.spot/cups.sh", isExecutable: true, contents: Data(script.utf8)),
            .init(path: "cups.spot/spot.toml", isExecutable: false, contents: Data("title = 'Cups'".utf8))
        ])
        let proof = try cups.signed(spot: "c1", over: base, by: AccountChain.derive(from: words, through: 0), key: AccountKey(words: words), handle: symbol, chop: travel.hash)
        let named = Dictionary(travel.blobs.map { (BLAKE3.name(of: $0), $0) }, uniquingKeysWith: { first, _ in first })
        let earlier = base.flatMap { _ in try? SpotPackage(contentsOf: root.appendingPathComponent("Cups.spot")).blobs } ?? [:]
        return cups.proving(proof) { hash in hash != travel.hash && isSwapped ? Data("symbol = \"bolt\"\n".utf8) : named[hash] ?? earlier[hash] }
    }

    func testAnOpenedForkNamesEveryAuthorOwnerFirstWithTheChopItsReleaseNames() async throws {
        let bob = "legal winner thank year wave sausage worth useful legal winner thank yellow".split(separator: " ").map(String.init)
        let file = root.appendingPathComponent("Cups.spot")
        let first = try chopped("star", by: SpotPackage.testWords, over: nil, script: "#!/bin/sh\n")
        try first.zip(to: file)
        try chopped("leaf", by: bob, over: first.proof, script: "#!/bin/sh\necho fork\n").zip(to: file)

        _ = await store.show(source: file.path)

        let authors = try XCTUnwrap(store.page?.authors)
        XCTAssertEqual(authors.map(\.handle), ["leaf", "star"])
        XCTAssertEqual(authors.map(\.signed), ["Version 2", "Version 1"])
        XCTAssertEqual(authors.map(\.isForkSource), [false, true])
        XCTAssertEqual(authors.map(\.chop.symbol), ["leaf", "star"])
    }

    func testAChopWhoseFilesDoNotMatchItsReleaseShowsTheMarkOfTheID() async throws {
        let file = root.appendingPathComponent("Cups.spot")
        try chopped("star", by: SpotPackage.testWords, over: nil, script: "#!/bin/sh\n", swapping: true).zip(to: file)

        _ = await store.show(source: file.path)

        XCTAssertEqual(store.page?.authors.map(\.chop), [.plain])
    }

    func testASpotPageNamesEachUseWithTheMacAccessItNeeds() async throws {
        let file = try spotFile("shots", "#!/bin/sh\nopenspot screen shot\n", toml: "title = 'Shots'\nuses = { screen = '', clipboard = '' }")

        _ = await store.show(source: file.path)

        let page = try XCTUnwrap(store.page)
        XCTAssertEqual(page.uses.map(\.id), [.clipboard, .screen])
        XCTAssertEqual(page.uses.first { $0.id == .screen }?.needs, [.screen])
        XCTAssertEqual(page.uses.first { $0.id == .clipboard }?.needs, [])
    }

    func testInstallOfAnOpenedFileAddsTheFileItRead() async throws {
        let file = try spotFile("cups", "#!/bin/sh\necho one\n", toml: "title = 'Cups'")
        _ = await store.show(source: file.path)

        try await installed("cups")

        XCTAssertEqual(try String(contentsOf: spots.appendingPathComponent("cups.spot/cups.sh"), encoding: .utf8), "#!/bin/sh\necho one\n")
        XCTAssertEqual(toasts, ["Installed Cups."])
        XCTAssertEqual(store.page?.button, .installed)
    }

    func testInstallOfAFileSignedAgainOverTheSameFilesAddsItsOwnProof() async throws {
        let file = try spotFile("cups", "#!/bin/sh\necho one\n", toml: "title = 'Cups'")
        _ = await store.show(source: file.path)
        try FileManager.default.removeItem(at: file)
        _ = try spotFile("cups", "#!/bin/sh\necho one\n", toml: "title = 'Cups'")
        let signed = try SpotPackage(contentsOf: file).proof?.text
        _ = await store.show(source: file.path)

        try await installed("cups")

        XCTAssertEqual(toasts, ["Installed Cups."])
        XCTAssertEqual(try String(contentsOf: spots.appendingPathComponent("cups.spot/.openspot/proof.jsonl"), encoding: .utf8), signed)
    }

    func testKeepBothOfAnOpenedFileRefusesAFileChangedSince() async throws {
        try "#!/bin/sh\necho mine\n".writeScript(to: spots.appendingPathComponent("cups.spot/cups.sh"), toml: "title = 'My cups'")
        let file = try spotFile("cups", "#!/bin/sh\necho one\n", toml: "title = 'Cups'")
        _ = await store.show(source: file.path)
        await store.installPage()
        try FileManager.default.removeItem(at: file)
        _ = try spotFile("cups", "#!/bin/sh\necho two\n", toml: "title = 'Cups'")

        await store.confirm(.keepBoth)

        XCTAssertFalse(exists("cups-2.spot"))
        XCTAssertEqual(toasts, ["The file changed after you looked at it, so Openspot added nothing. Open it again to see it."])
    }

    func testKeepBothOfAnOpenedFileGivesANewID() async throws {
        try "#!/bin/sh\necho mine\n".writeScript(to: spots.appendingPathComponent("cups.spot/cups.sh"), toml: "title = 'My cups'")
        let file = try spotFile("cups", "#!/bin/sh\necho one\n", toml: "title = 'Cups'")
        _ = await store.show(source: file.path)

        await store.installPage()
        await store.confirm(.keepBoth)

        XCTAssertEqual(try String(contentsOf: spots.appendingPathComponent("cups-2.spot/cups.sh"), encoding: .utf8), "#!/bin/sh\necho one\n")
        XCTAssertTrue(try String(contentsOf: spots.appendingPathComponent("cups.spot/cups.sh"), encoding: .utf8).contains("mine"))
        XCTAssertEqual(toasts, ["Installed Cups as cups-2."])
    }

    func testAnUpdateThatAsksForANewPowerShowsUpdateAndNamesOnlyThatPower() async throws {
        await store.read()
        store.choose(.source(.builtIn(examples)))
        try await installed("clock")
        try release("clock", "#!/bin/sh\npbcopy\n", toml: "title = 'Clock'\nuses = { clipboard = '', network = '' }\n")
        await store.read()
        store.choose(.mine)

        await store.open("clock")
        XCTAssertEqual(store.page?.button, .update)
        XCTAssertEqual(marks, ["clock update", "mine", "timer core"])
        await store.update("clock")

        guard case .update(let change)? = store.ask else { return XCTFail("No review of the update") }
        XCTAssertEqual(change.powers, ["Uses clipboard, network", "Can also: Copy with pbcopy in place of openspot clipboard"])
        XCTAssertFalse(try String(contentsOf: spots.appendingPathComponent("clock.spot/clock.sh"), encoding: .utf8).contains("pbcopy"))

        await store.confirm()

        XCTAssertTrue(try String(contentsOf: spots.appendingPathComponent("clock.spot/clock.sh"), encoding: .utf8).contains("pbcopy"))
        XCTAssertEqual(store.page?.button, .installed)
    }

    func testUpdateRefusesASourceFolderChangedSinceItsReview() async throws {
        await store.read()
        store.choose(.source(.builtIn(examples)))
        try await installed("clock")
        try release("clock", "#!/bin/sh\npbcopy\n", toml: "title = 'Clock'\nuses = { clipboard = '' }\n")
        await store.read()
        await store.update("clock")
        try release("clock", "#!/bin/sh\npbcopy\n", toml: "title = 'Clock'\nuses = { clipboard = '', network = '' }\n")

        await store.confirm()

        XCTAssertFalse(try String(contentsOf: spots.appendingPathComponent("clock.spot/clock.sh"), encoding: .utf8).contains("pbcopy"))
        XCTAssertEqual(toasts.last, "The file changed after you looked at it, so Openspot added nothing. Open it again to see it.")
    }

    func testAnEditedCopyShowsEditedAndRevertAsksReplace() async throws {
        await store.read()
        store.choose(.source(.builtIn(examples)))
        try await installed("clock")
        try "#!/bin/sh\necho edited\n".write(to: spots.appendingPathComponent("clock.spot/clock.sh"), atomically: true, encoding: .utf8)
        await store.read()
        store.choose(.mine)
        await store.open("clock")
        XCTAssertEqual(store.page?.button, .edited)
        XCTAssertEqual(store.page?.from, "From Openspot")

        await store.revert("clock")
        guard case .revert(let change)? = store.ask else { return XCTFail("No Replace question") }
        XCTAssertEqual(change.name, "Clock")
        await store.confirm(.replace)

        XCTAssertEqual(try String(contentsOf: spots.appendingPathComponent("clock.spot/clock.sh"), encoding: .utf8), "#!/bin/sh\necho one\n")
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: trash.path).count, 1)
        XCTAssertEqual(store.page?.button, .installed)
    }

    func testAddSourceListsItsSpotsAndRemoveDropsIt() async throws {
        let friends = try friends()
        await store.read()

        await store.addSource(friends.path)

        XCTAssertEqual(places.config.read().stores.map(\.url.path), [friends.path])
        XCTAssertEqual(store.place, .source(StoreSource(url: friends)))
        XCTAssertEqual(marks, ["ports"])
        await store.removeSource(StoreSource(url: friends))
        XCTAssertEqual(places.config.read().stores, [])
        XCTAssertEqual(store.place, .mine)
    }

    func testASpotWithViewsOfAStoreNamesTheCommandLineToolsOnAMacWithoutThem() async throws {
        let friends = root.appendingPathComponent("friends", isDirectory: true)
        try "#!/bin/sh\n".writeScript(to: friends.appendingPathComponent("dial.spot/dial.sh"), toml: "title = 'Dial'\nviews = ['dial.swift']")
        try "import SwiftUI\n".write(to: friends.appendingPathComponent("dial.spot/dial.swift"), atomically: true, encoding: .utf8)
        try "#!/bin/sh\n".writeScript(to: friends.appendingPathComponent("ports.spot/ports.sh"), toml: "title = 'Ports'")
        _ = try places.config.change { $0.add(store: StoreSource(url: friends)) }
        let store = Store(places: places, tools: root.appendingPathComponent("no-tools", isDirectory: true))
        await store.read()
        store.choose(.source(StoreSource(url: friends)))

        await store.open("dial")
        let dial = store.page?.trust.first { $0.title == "Needs" }?.words
        await store.open("ports")
        let ports = store.page?.trust.first { $0.title == "Needs" }

        XCTAssertEqual(dial, ["The Command Line Tools, to build its views. Run `xcode-select --install`."])
        XCTAssertNil(ports)
        await store.open("dial")
        await store.installPage()
        XCTAssertNil(store.ask, "an install from the page asked again, as if the page showed another review")
    }

    func testAFolderWithNoSpotIsRefusedWithItsReasonAndNoToast() async throws {
        let empty = root.appendingPathComponent("empty", isDirectory: true)
        try FileManager.default.createDirectory(at: empty, withIntermediateDirectories: true)
        await store.read()

        let failure = await store.addSource(empty.path)

        XCTAssertEqual(failure, "empty has no spot folder, so it cannot be a store. Pick a folder that holds a folder such as weather.spot.")
        XCTAssertEqual(toasts, [])
        XCTAssertEqual(places.config.read().stores, [])
    }

    func testAGoneSourceIsMarkedMissing() async throws {
        let gone = root.appendingPathComponent("gone", isDirectory: true)
        _ = try places.config.change { $0.add(store: StoreSource(url: gone)) }

        await store.read()

        XCTAssertEqual(store.state(of: StoreSource(url: gone)), .gone)
    }

    func testStoreOpenAsksTheRunningAppToShowIt() async throws {
        let app = FakeRunningApp()
        let api = CommandAPI(mac: Mac(), places: places, app: app)

        let answer = try await XCTUnwrap(api.work(for: CommandRequest(arguments: ["store", "open", "clock"], folder: root.path), input: { "" }))()
        let searched = try await XCTUnwrap(api.work(for: CommandRequest(arguments: ["store", "open", "--search", "a clock"], folder: root.path), input: { "" }))()
        let unknown = try await XCTUnwrap(api.work(for: CommandRequest(arguments: ["store", "open", "nope"], folder: root.path), input: { "" }))()

        XCTAssertEqual(answer.code, 0, answer.errors)
        XCTAssertEqual(searched.code, 0, searched.errors)
        let opened = await app.opened
        XCTAssertEqual(opened, ["store clock", "store search a clock"])
        XCTAssertEqual(unknown.code, 1)
        XCTAssertEqual(unknown.errors, "`nope` is not a spot of the Store. Run `openspot store list` to see each one.\n")
    }

    func testStoreOpenWithAFileShowsTheReviewOfThatSpotFolder() async throws {
        let app = FakeRunningApp()
        let api = CommandAPI(mac: Mac(), places: places, app: app)
        let spot = root.appendingPathComponent("given/clock.spot")
        try FileManager.default.createDirectory(at: spot, withIntermediateDirectories: true)

        let answer = try await XCTUnwrap(api.work(for: CommandRequest(arguments: ["store", "open", "--file", spot.path], folder: root.path), input: { "" }))()
        let link = try await XCTUnwrap(api.work(for: CommandRequest(arguments: ["store", "open", "--file", "https://example.com/clock.spot"], folder: root.path), input: { "" }))()
        let plain = try await XCTUnwrap(api.work(for: CommandRequest(arguments: ["store", "open", "--file", root.path], folder: root.path), input: { "" }))()

        XCTAssertEqual(answer.code, 0, answer.errors)
        XCTAssertEqual(link.code, 0, link.errors)
        let opened = await app.opened
        XCTAssertEqual(opened, ["store source \(spot.path)", "store source https://example.com/clock.spot"])
        XCTAssertEqual(plain.code, 1)
        XCTAssertEqual(plain.errors, "`\(root.path)` is not a spot folder or a link to one spot. Give the path of a folder whose name ends in .spot, or an https link to one spot.\n")
    }
}
