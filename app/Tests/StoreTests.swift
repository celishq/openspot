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
        places = .test(in: root)
        try "#!/bin/sh\n".writeScript(to: core.appendingPathComponent("timer.spot/timer.sh"), toml: "title = 'Timer'\ndetail = 'Counts down'")
        try "#!/bin/sh\necho one\n".writeScript(to: examples.appendingPathComponent("clock.spot/clock.sh"), toml: "title = 'Clock'\ndetail = 'Tells the time'")
        try "#!/bin/sh\npbcopy\n".writeScript(to: examples.appendingPathComponent("paste.spot/paste.sh"), toml: "title = 'Paste'\nuses = { power = '' }")
        try relayStore.keepEachSpot()
        try "#!/bin/sh\n".writeScript(to: spots.appendingPathComponent("mine.spot/mine.sh"), toml: "title = 'Mine'")
        store = Store(places: places, changed: { [weak self] in self?.changes += 1 },
            installed: { [weak self] id, _ in
                self?.landed.append(id)
                return self?.movedOff ?? []
            },
            toast: { [weak self] in self?.toasts.append($0.words) })
    }

    private var spots: URL { root.appendingPathComponent("spots", isDirectory: true) }
    private var core: URL { root.appendingPathComponent("core", isDirectory: true) }
    private var relayStore: RelayStore { places.defaultStore(in: Config()) }
    private var relay: StoreSource { .relay(relayStore) }
    private var examples: URL { relayStore.folder }
    private var trash: URL { root.appendingPathComponent("trash", isDirectory: true) }

    private func exists(_ path: String) -> Bool {
        FileManager.default.fileExists(atPath: spots.appendingPathComponent(path).path)
    }

    private func installed(_ id: String) async throws {
        if store.page?.id != id { await store.open(id) }
        await store.installPage()
        XCTAssertNil(store.ask)
    }

    private var marks: [String] {
        store.cards.map { card in card.copy == .missing || (store.place == .mine && card.copy == .same) ? card.id : "\(card.id) \(card.copy.rawValue)" }
    }

    func testItListsMySpotsThenTheRelayStoreAndNoBuiltInStore() async throws {
        await store.read()

        XCTAssertEqual(store.sources, [relay])
        XCTAssertEqual(store.place, .mine)
        XCTAssertEqual(marks, ["mine", "timer core"])
    }

    func testTheStoreListsNoBuiltInStoreEvenWhenTheFolderItOnceShippedIsGiven() async throws {
        let shipped = root.appendingPathComponent("shipped", isDirectory: true)
        try "#!/bin/sh\n".writeScript(to: shipped.appendingPathComponent("year.spot/year.sh"), toml: "title = 'Year'")
        let store = Store(places: .test(["OPENSPOT_SPOTS": spots.path, "OPENSPOT_CORE": core.path, "OPENSPOT_STORE": shipped.path]))

        await store.read()

        XCTAssertEqual(store.sources, [])
    }

    func testASourceListsTheSpotsYouLackBeforeTheOnesYouHaveAndMarksThem() async throws {
        try FileManager.default.copyItem(at: examples.appendingPathComponent("clock.spot"), to: spots.appendingPathComponent("clock.spot"))
        await store.read()

        store.choose(.source(relay))

        XCTAssertEqual(marks, ["paste", "clock same"])
    }

    func testAnInstallKeepsTheOrderOfTheOpenStoreAndTheNextStoreSortsItAgain() async throws {
        await store.read()
        store.choose(.source(relay))
        XCTAssertEqual(marks, ["clock", "paste"])

        try await installed("clock")
        try "#!/bin/sh\n".writeScript(to: examples.appendingPathComponent("alarm.spot/alarm.sh"), toml: "title = 'Alarm'")
        await store.read()

        XCTAssertEqual(marks, ["clock same", "paste", "alarm"])

        store = Store(places: places)
        await store.read()
        store.choose(.source(relay))

        XCTAssertEqual(marks, ["alarm", "paste", "clock same"])
    }

    func testTheSearchKeepsOnlyTheCardsOfThePlaceThatMatch() async throws {
        await store.read()
        store.choose(.source(relay))

        store.search("tells")

        XCTAssertEqual(marks, ["clock"])
        store.choose(.mine)
        XCTAssertEqual(marks, [])
    }

    func testTheSearchRanksCardsByWordsInAnyOrderAsThePanelDoes() async throws {
        try "#!/bin/sh\n".writeScript(to: examples.appendingPathComponent("zones.spot/zones.sh"), toml: "title = 'Time Zones'")
        await store.read()
        store.choose(.source(relay))

        store.search("time")
        XCTAssertEqual(marks, ["zones", "clock"])

        store.search("the tells")
        XCTAssertEqual(marks, ["clock"])
    }

    func testOpenWithAnIDShowsThePageOfThatSpotInItsPlace() async throws {
        try "# Clock\n\nTells the time.\n".write(to: examples.appendingPathComponent("clock.spot/readme.md"), atomically: true, encoding: .utf8)
        let day = try XCTUnwrap(ISO8601DateFormatter().date(from: "2031-11-03T12:00:00Z"))
        try examples.appendingPathComponent("clock.spot").signSpot(at: day)

        let found = await store.show("clock", search: nil)

        XCTAssertTrue(found)
        XCTAssertEqual(store.place, .source(relay))
        let page = try XCTUnwrap(store.page)
        XCTAssertEqual(page.id, "clock")
        XCTAssertEqual(page.facts.date, "3 Nov 2031")
        XCTAssertEqual(page.readme.text, "# Clock\n\nTells the time.\n")
        XCTAssertEqual(page.copy, .missing)
        XCTAssertEqual(page.trust.map(\.title), ["Files", "Level"])
    }

    func testASpotDrawsAViewOfItsOwnOnlyOnceItIsInstalled() async throws {
        let toml = examples.appendingPathComponent("clock.spot/spot.toml")
        try (String(contentsOf: toml, encoding: .utf8) + "\nviews = ['face.swift']\n").write(to: toml, atomically: true, encoding: .utf8)
        try sample("import SwiftUI\n", to: "clock.spot/face.swift")
        try sample("frame=\nclass=gap-inner\n\nface=now\nclass=hidden card:flex\n", to: "clock.spot/samples/1-evening.frame")
        try relayStore.keepEachSpot()
        await store.read()

        store.choose(.source(relay))
        await store.open("clock")

        XCTAssertEqual(store.cards.first { $0.id == "clock" }?.samples.card.state.face, .empty)
        XCTAssertEqual(store.page?.samples.hidesView(of: "1-evening.frame"), true)

        try await installed("clock")
        store.choose(.mine)
        await store.open("clock")

        XCTAssertEqual(store.cards.first { $0.id == "clock" }?.samples.card.state.face.draws(on: .wide), true)
        XCTAssertEqual(store.page?.samples.hidesView(of: "1-evening.frame"), false)
    }

    func testASourceCardCarriesTheCardOfItsSampleData() async throws {
        try sample("frame=\nclass=gap-inner\n\ntext=time\nclass=hidden card:flex\nvalue=21:45\n", to: "clock.spot/samples/1-evening.frame")
        await store.read()

        store.choose(.source(relay))

        let clock = try XCTUnwrap(store.cards.first { $0.id == "clock" })
        XCTAssertEqual(clock.samples.size, .wide)
        XCTAssertTrue(clock.samples.face.draws(on: .wide))
        let paste = try XCTUnwrap(store.cards.first { $0.id == "paste" })
        XCTAssertEqual(paste.samples.size, .strip)
        XCTAssertFalse(paste.samples.drawsCard)
        XCTAssertTrue(clock.samples.drawsCard)
        XCTAssertFalse(paste.samples.face.draws(on: .strip))
    }

    func testAPlainOpenShowsTheRelayStoreAnUnknownIDNothingAndTextTheFirstSourceThatHasAMatch() async throws {
        let plain = await store.show(nil, search: nil)

        XCTAssertTrue(plain)
        XCTAssertEqual(store.place, .source(relay))
        XCTAssertNil(store.page)

        let unknown = await store.show("nope", search: nil)

        XCTAssertFalse(unknown)
        XCTAssertNil(store.page)

        let found = await store.show(nil, search: "paste")

        XCTAssertTrue(found)
        XCTAssertEqual(store.query, "paste")
        XCTAssertEqual(store.place, .source(relay))
        XCTAssertEqual(marks, ["paste"])
    }

    func testTheTrustLinesOfAPageNameWhatTheSpotUses() async throws {
        await store.read()
        store.choose(.source(relay))

        await store.open("paste")

        let trust = try XCTUnwrap(store.page?.trust)
        XCTAssertEqual(trust.first { $0.title == "Uses" }?.words, ["power"])
        XCTAssertNil(trust.first { $0.title == "Also does" })
        XCTAssertEqual(trust.first { $0.title == "Files" }?.words, ["paste.spot/paste.sh", "paste.spot/spot.toml"])
        XCTAssertEqual(store.page?.facts.files, "2 files")
    }

    func testACoreSpotIsLockedInMySpots() async throws {
        await store.read()

        await store.open("timer")

        XCTAssertEqual(store.page?.copy, .core)
    }

    func testAnOpenPageOffersInstallOnceItsSpotIsRemovedElsewhere() async throws {
        await store.read()
        store.choose(.source(relay))
        await store.open("paste")
        await store.installPage()
        XCTAssertEqual(store.page?.copy, .same)

        try FileManager.default.removeItem(at: spots.appendingPathComponent("paste.spot"))
        await store.read()

        XCTAssertEqual(store.page?.id, "paste")
        XCTAssertEqual(store.page?.copy, .missing)
    }

    func testInstallFromAPageWhoseSourceChangedSinceShowsThePageAgain() async throws {
        await store.read()
        store.choose(.source(relay))
        await store.open("clock")
        try "main = 'clock.sh'\ntitle = 'Clock'\nuses = { network = '' }".write(to: examples.appendingPathComponent("clock.spot/spot.toml"), atomically: true, encoding: .utf8)
        try examples.appendingPathComponent("clock.spot").signSpot()

        await store.installPage()

        XCTAssertNil(store.ask)
        XCTAssertFalse(exists("clock.spot"))
        XCTAssertEqual(store.page?.trust.first { $0.title == "Uses" }?.words, ["network"])
        XCTAssertEqual(toasts, ["Clock changed after you opened its page, so Openspot added nothing. Read it again."])
    }

    func testThePageOfASpotWithFullAccessWarnsBeforeInstallAndOthersDoNot() async throws {
        await store.read()
        store.choose(.source(relay))
        await store.open("paste")
        XCTAssertNil(store.page?.warning)

        try "main = 'clock.sh'\ntitle = 'Clock'\nfiles = ['/tmp/openspot-taxes']\n[uses.network]\n'api.koinly.io' = 'Uploads.'".write(to: examples.appendingPathComponent("clock.spot/spot.toml"), atomically: true, encoding: .utf8)
        try examples.appendingPathComponent("clock.spot").signSpot()
        await store.open("clock")
        XCTAssertEqual(store.page?.warning?.text, "Can read /tmp/openspot-taxes and send what it reads to api.koinly.io, only when you use it.")

        try "main = 'clock.sh'\ntitle = 'Clock'\nuses = { full-access = 'Drives Music.' }".write(to: examples.appendingPathComponent("clock.spot/spot.toml"), atomically: true, encoding: .utf8)
        try examples.appendingPathComponent("clock.spot").signSpot()
        await store.open("clock")

        XCTAssertEqual(store.page?.warning, Remark(
            "Clock runs outside the sandbox. It can read and change your files, reach the network and control your other apps, with each permission you gave Openspot. Install it only if you trust @tester·mawz6b.",
            symbol: "exclamationmark.shield.fill", tone: .warn
        ))
        await store.installPage()
        XCTAssertEqual(store.page?.copy, .same)
        XCTAssertNil(store.page?.warning)
    }

    func testAReadDuringTheOpenOfAnotherPageKeepsThatPage() async throws {
        await store.read()
        store.choose(.source(relay))
        await store.open("paste")

        for _ in 0..<20 {
            let opening = Task { await store.open("clock") }
            await store.read()
            await opening.value
            XCTAssertEqual(store.page?.id, "clock")
            await store.open("paste")
        }
    }

    func testInstallOrKeepBothFromAPageInstallsTheSpot() async throws {
        try "#!/bin/sh\necho mine\n".writeScript(to: spots.appendingPathComponent("clock.spot/clock.sh"), toml: "title = 'My clock'")
        await store.read()
        store.choose(.source(relay))
        await store.open("paste")

        await store.installPage()

        XCTAssertTrue(exists("paste.spot/paste.sh"))

        await store.open("clock")
        await store.installPage()
        await store.confirm(.keepBoth)

        XCTAssertTrue(exists("clock-2.spot/clock.sh"))
    }

    func testInstallFromThePageCopiesAtOnceWithItsSampleCardTellsAndLandsTheSpot() async throws {
        try sample("frame=\n\ntext=one\nclass=hidden card:flex\nvalue=1\n", to: "paste.spot/samples/1.frame")
        try examples.appendingPathComponent("paste.spot").signSpot()
        await store.read()
        store.choose(.source(relay))
        await store.open("paste")
        XCTAssertFalse(exists("paste.spot"))
        XCTAssertEqual(store.page?.samples.size, .wide)

        await store.installPage()

        XCTAssertTrue(exists("paste.spot/paste.sh"))
        XCTAssertNil(store.ask)
        XCTAssertEqual(store.page?.copy, .same)
        XCTAssertEqual(marks, ["clock", "paste same"])
        XCTAssertEqual(toasts, ["Installed Paste."])
        XCTAssertEqual(changes, 1)
        XCTAssertEqual(landed, ["paste"])
    }

    func testAnInstallNamesTheSpotsItsLandingMovedOffThePanel() async throws {
        movedOff = ["Clock", "Disk"]
        await store.read()
        store.choose(.source(relay))

        try await installed("paste")

        XCTAssertEqual(toasts, ["Installed Paste. Moved Clock, Disk off the panel."])
    }

    func testKeepBothRefusesASourceFolderChangedSinceItsQuestion() async throws {
        try "#!/bin/sh\necho mine\n".writeScript(to: spots.appendingPathComponent("paste.spot/paste.sh"), toml: "title = 'My paste'")
        await store.read()
        store.choose(.source(relay))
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
        store.choose(.source(relay))
        await store.open("paste")
        await store.installPage()

        store.dismissAsk()

        XCTAssertNil(store.ask)
        XCTAssertFalse(exists("paste-2.spot"))
    }

    func testTheListOfMySpotsHoldsASpotRightAfterItsInstall() async throws {
        await store.read()
        store.choose(.source(relay))

        try await installed("clock")
        store.choose(.mine)

        XCTAssertEqual(marks, ["clock", "mine", "timer core"])
    }

    func testASameIDInstallAsksFirstAndKeepBothGivesANewID() async throws {
        try "#!/bin/sh\necho mine\n".writeScript(to: spots.appendingPathComponent("clock.spot/clock.sh"), toml: "title = 'My clock'")
        await store.read()
        store.choose(.source(relay))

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

    private func offer(_ id: String) -> SpotCopy? {
        store.offered.first { $0.id == id }?.copy
    }

    private func signed(_ id: String, _ body: String, by words: [String], over base: SpotProof? = nil, extra: String? = nil) throws -> SpotPackage {
        var files: [SpotPackage.File] = [
            .init(path: "\(id).spot/\(id).sh", isExecutable: true, contents: Data(body.utf8)),
            .init(path: "\(id).spot/spot.toml", isExecutable: false, contents: Data("id = '\(id)'\ntitle = '\(id.capitalized)'\n".utf8))
        ]
        if let extra { files.append(.init(path: "\(id).spot/\(extra)", isExecutable: false, contents: Data("more".utf8))) }
        return try SpotPackage(naming: files).proven(spot: id, words: words, over: base)
    }

    func testAnOpenedForkOfYourSpotIsOfferedAndKeepBothIsItsDefault() async throws {
        let yours = try signed("cups", "#!/bin/sh\necho one\n", by: DemoAccount.alice.words)
        try yours.add(to: spots)
        let file = root.appendingPathComponent("Cups Fork.spot")
        try signed("cups", "#!/bin/sh\necho fork\n", by: DemoAccount.bob.words, over: yours.proof).zip(to: file)

        _ = await store.show(source: file.path)

        XCTAssertEqual(offer("cups"), .missing)
        XCTAssertEqual(store.page?.copy, .missing)
        await store.installPage()
        guard case .clash(let review)? = store.ask else { return XCTFail("No question: \(String(describing: store.ask)) \(toasts)") }
        XCTAssertTrue(review.isByAnother)
        await store.confirm(.keepBoth)
        XCTAssertTrue(exists("cups-2.spot/cups.sh"))
    }

    func testAnOpenedEarlierVersionReplacesTheWholeSpotAndThenIsInstalled() async throws {
        let first = try signed("cups", "#!/bin/sh\necho one\n", by: DemoAccount.alice.words)
        try signed("cups", "#!/bin/sh\necho two\n", by: DemoAccount.alice.words, over: first.proof, extra: "new.txt").add(to: spots)
        let file = root.appendingPathComponent("Cups.spot")
        try first.zip(to: file)
        _ = await store.show(source: file.path)
        XCTAssertEqual(offer("cups"), .missing)

        await store.installPage()
        guard case .clash(let review)? = store.ask else { return XCTFail("No question: \(String(describing: store.ask)) \(toasts)") }
        XCTAssertFalse(review.isByAnother)
        await store.confirm(.replace)

        XCTAssertEqual(try String(contentsOf: spots.appendingPathComponent("cups.spot/cups.sh"), encoding: .utf8), "#!/bin/sh\necho one\n")
        XCTAssertFalse(exists("cups.spot/new.txt"))
        XCTAssertEqual(offer("cups"), .same)
        XCTAssertEqual(store.page?.copy, .same)
    }

    func testAnOpenedFileWinsOverTheStoreSpotOfItsIDAndItsPageComesBack() async throws {
        await store.read()
        store.choose(.source(relay))
        try await installed("clock")
        let file = try spotFile("clock", "#!/bin/sh\necho old\n", toml: "title = 'Old clock'")

        _ = await store.show(source: file.path)

        XCTAssertEqual(store.offered.filter { $0.id == "clock" }.map(\.spot.name), ["Old clock"])
        XCTAssertEqual(offer("clock"), .missing)
        await store.open("paste")
        _ = await store.show("clock", search: nil)
        XCTAssertEqual(store.page?.spot.name, "Old clock")
        XCTAssertEqual(store.page?.copy, .missing)
    }

    func testAStoreSpotWhoseFilesDifferFromYoursIsOfferedWhoeverSignedYours() async throws {
        await store.read()
        store.choose(.source(relay))
        try await installed("clock")
        XCTAssertEqual(offer("clock"), .same)
        try "#!/bin/sh\necho edited\n".writeScript(to: spots.appendingPathComponent("clock.spot/clock.sh"))
        try signed("paste", "#!/bin/sh\n", by: DemoAccount.bob.words).add(to: spots)

        await store.read()

        XCTAssertEqual(offer("clock"), .missing)
        XCTAssertEqual(offer("paste"), .missing)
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
        store.choose(.source(relay))

        await store.open("clock")
        let sampled = try XCTUnwrap(store.page)
        await store.open("paste")
        let plain = try XCTUnwrap(store.page)

        XCTAssertEqual(sampled.samples.all.map(\.title), ["Evening", "Late"])
        XCTAssertEqual(sampled.samples.face, sampled.samples.all.first?.frame.face)
        XCTAssertEqual(plain.samples.all, [])
    }

    func testAPageShowsItsFirstSampleAtItsOwnSizeAndOffersEachSizeItDrawsThenItsSheet() async throws {
        try sample("frame=\nclass=gap-inner\n\ntext=time\nclass=hidden card:flex\nvalue=21:45\n", to: "clock.spot/samples/1-evening.frame")
        try sample("item=a\ntitle=Stand-up\n", to: "clock.spot/samples/2-meetings.frame")
        await store.read()
        store.choose(.source(relay))

        await store.open("clock")
        let samples = try XCTUnwrap(store.page?.samples)

        XCTAssertEqual(store.shown, SampleChoice(sample: "1-evening.frame", size: .card(samples.size)))
        XCTAssertEqual(samples.sizes(of: "1-evening.frame"), SpotSize.all.map(SampleSize.card))
        XCTAssertEqual(samples.sizes(of: "2-meetings.frame"), [.sheet])
        XCTAssertEqual(samples.all.map(\.sizes), [SpotSize.all.map(SampleSize.card), [.sheet]])
    }

    func testASampleThatLacksTheShownFormShowsItsFirst() async throws {
        try sample("frame=\nclass=gap-inner\n\ntext=time\nclass=hidden card:flex\nvalue=21:45\n", to: "clock.spot/samples/1-evening.frame")
        try sample("item=a\ntitle=Stand-up\n", to: "clock.spot/samples/2-meetings.frame")
        await store.read()
        store.choose(.source(relay))
        await store.open("clock")

        store.show(size: .card(.large))
        store.show(sample: "2-meetings.frame")
        XCTAssertEqual(store.shown, SampleChoice(sample: "2-meetings.frame", size: .sheet))
        store.show(sample: "1-evening.frame")
        XCTAssertEqual(store.shown, SampleChoice(sample: "1-evening.frame", size: .card(.small)))
        store.show(sample: "1-evening.frame")
        store.show(size: .card(.wide))
        XCTAssertEqual(store.shown, SampleChoice(sample: "1-evening.frame", size: .card(.wide)))
    }

    func testTheShownSampleHoldsWhenThePageReadsAgainAndAPageWithNoSampleShowsNone() async throws {
        try sample("frame=\nclass=gap-inner\n\ntext=time\nclass=hidden card:flex\nvalue=21:45\n", to: "clock.spot/samples/1-evening.frame")
        try sample("item=a\ntitle=Stand-up\n", to: "clock.spot/samples/2-meetings.frame")
        await store.read()
        store.choose(.source(relay))
        await store.open("clock")

        store.show(sample: "2-meetings.frame")
        try sample("item=b\ntitle=Early\n", to: "clock.spot/samples/0-early.frame")
        await store.read()
        XCTAssertEqual(store.shown, SampleChoice(sample: "2-meetings.frame", size: .sheet))

        await store.open("paste")
        XCTAssertNil(store.shown)
    }

    private func sample(_ text: String, to path: String) throws {
        let url = examples.appendingPathComponent(path)
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try text.write(to: url, atomically: true, encoding: .utf8)
    }

    func testAnOpenedSpotFileShowsItsPageWithItsTrustLines() async throws {
        let file = try spotFile("cups", "#!/bin/sh\npbcopy\n", toml: "title = 'Cups'\nuses = { power = '' }")

        let isShown = await store.show(source: file.path)

        XCTAssertTrue(isShown)
        XCTAssertEqual(store.place.source?.url, file)
        XCTAssertEqual(store.sources.last?.name, "Cups.spot")
        let page = try XCTUnwrap(store.page)
        XCTAssertEqual(page.id, "cups")
        XCTAssertEqual(page.copy, .missing)
        XCTAssertEqual(page.trust.first, ReviewLine(section: .uses, words: ["power"]))
        XCTAssertNil(page.trust.first { $0.title == "Also does" })
    }

    func testAnOpenedSpotFileWhoseOpenedCopyLostItsFilesOpensItAgain() throws {
        let file = try spotFile("cups", "#!/bin/sh\n", toml: "title = 'Cups \(UUID().uuidString)'")
        let opened = try XCTUnwrap(StoreSource(file: file).spots().first?.spots.first?.folder)
        for name in try FileManager.default.contentsOfDirectory(atPath: opened.path) {
            try FileManager.default.removeItem(at: opened.appendingPathComponent(name))
        }

        let again = try StoreSource(file: file)

        XCTAssertEqual(again.spots().map(\.id), ["cups"])
    }

    func testACardOfMySpotsNamesTheAccountThatSignedItAndAnUnsignedOneNamesNone() async throws {
        let words = DemoAccount.alice.words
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
        XCTAssertEqual(store.page?.history.authors.map(\.account), [chain.id, account.id])
    }

    func testAnOpenedSpotFileNamesTheKeyThatSignedItAndAnUnsignedOneNamesNone() async throws {
        let words = DemoAccount.alice.words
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
        XCTAssertEqual(store.page?.history.authors, [Author(account: account.id, handle: "kolom", chop: .plain, versions: [1], shortKey: AccountKey.short(AccountKey.npub(of: account.current)))])

        let chop = places.chop(of: account.id).url
        try FileManager.default.createDirectory(at: chop, withIntermediateDirectories: true)
        try "symbol = \"star\"\n".write(to: chop.appendingPathComponent("chop.toml"), atomically: true, encoding: .utf8)
        _ = await store.show(source: plain.path)
        _ = await store.show(source: file.path)
        XCTAssertEqual(store.page?.history.authors.first?.chop.symbol, "star")

        _ = await store.show(source: plain.path)
        XCTAssertEqual(store.page?.id, "mugs")
        XCTAssertEqual(store.page?.history.authors, [])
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
        let named = Dictionary(travel.blobs.map { (FileHash.name(of: $0), $0) }, uniquingKeysWith: { first, _ in first })
        let earlier = base.flatMap { _ in try? SpotPackage(contentsOf: root.appendingPathComponent("Cups.spot")).blobs } ?? [:]
        return cups.proving(proof) { hash in hash != travel.hash && isSwapped ? Data("symbol = \"bolt\"\n".utf8) : named[hash] ?? earlier[hash] }
    }

    func testAnOpenedForkNamesEveryAuthorOwnerFirstWithTheChopItsReleaseNames() async throws {
        let bob = "legal winner thank year wave sausage worth useful legal winner thank yellow".split(separator: " ").map(String.init)
        let file = root.appendingPathComponent("Cups.spot")
        let first = try chopped("star", by: DemoAccount.alice.words, over: nil, script: "#!/bin/sh\n")
        try first.zip(to: file)
        try chopped("leaf", by: bob, over: first.proof, script: "#!/bin/sh\necho fork\n").zip(to: file)

        _ = await store.show(source: file.path)

        let authors = try XCTUnwrap(store.page?.history.authors)
        XCTAssertEqual(authors.map(\.handle), ["leaf", "star"])
        XCTAssertEqual(authors.map(\.signed), ["Version 2", "Version 1"])
        XCTAssertEqual(authors.map(\.isForkSource), [false, true])
        XCTAssertEqual(authors.map(\.chop.symbol), ["leaf", "star"])
    }

    func testAnOpenedFileShowsItsOwnChopOverTheCopyThatAnEarlierSpotBrought() async throws {
        let file = root.appendingPathComponent("Cups.spot")
        let earlier = try chopped("leaf", by: DemoAccount.alice.words, over: nil, script: "#!/bin/sh\n")
        places.proofs.keepChops(of: try XCTUnwrap(earlier.proof)) { earlier.blobs[$0] }
        try chopped("star", by: DemoAccount.alice.words, over: nil, script: "#!/bin/sh\necho two\n").zip(to: file)

        _ = await store.show(source: file.path)

        XCTAssertEqual(store.page?.history.authors.map(\.chop.symbol), ["star"])
    }

    func testAChopWhoseFilesDoNotMatchItsReleaseShowsTheMarkOfTheID() async throws {
        let file = root.appendingPathComponent("Cups.spot")
        try chopped("star", by: DemoAccount.alice.words, over: nil, script: "#!/bin/sh\n", swapping: true).zip(to: file)

        _ = await store.show(source: file.path)

        XCTAssertEqual(store.page?.history.authors.map(\.chop), [.plain])
    }

    func testInstallOfAnOpenedFileAddsTheFileItRead() async throws {
        let file = try spotFile("cups", "#!/bin/sh\necho one\n", toml: "title = 'Cups'")
        _ = await store.show(source: file.path)

        try await installed("cups")

        XCTAssertEqual(try String(contentsOf: spots.appendingPathComponent("cups.spot/cups.sh"), encoding: .utf8), "#!/bin/sh\necho one\n")
        XCTAssertEqual(toasts, ["Installed Cups."])
        XCTAssertEqual(store.page?.copy, .same)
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

    func testASpotWithViewsOfAStoreNamesTheCommandLineToolsOnAMacWithoutThem() async throws {
        let friends = root.appendingPathComponent("friends", isDirectory: true)
        try "#!/bin/sh\n".writeScript(to: friends.appendingPathComponent("dial.spot/dial.sh"), toml: "title = 'Dial'\nviews = ['dial.swift']")
        try "import SwiftUI\n".write(to: friends.appendingPathComponent("dial.spot/dial.swift"), atomically: true, encoding: .utf8)
        try "#!/bin/sh\n".writeScript(to: friends.appendingPathComponent("ports.spot/ports.sh"), toml: "title = 'Ports'")
        let store = Store(places: places, tools: root.appendingPathComponent("no-tools", isDirectory: true))
        _ = await store.show(source: friends.path)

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

    func testStoreOpenAsksTheRunningAppToShowIt() async throws {
        let app = FakeRunningApp()
        let api = CommandAPI(mac: Mac(), places: places, app: app)

        let answer = try await XCTUnwrap(api.work(for: CommandRequest(arguments: ["store", "open", "clock"], folder: root.path)))()
        let searched = try await XCTUnwrap(api.work(for: CommandRequest(arguments: ["store", "open", "--search", "a clock"], folder: root.path)))()
        let unknown = try await XCTUnwrap(api.work(for: CommandRequest(arguments: ["store", "open", "nope"], folder: root.path)))()

        XCTAssertEqual(answer.code, 0, answer.errors)
        XCTAssertEqual(searched.code, 0, searched.errors)
        let opened = await app.opened
        XCTAssertEqual(opened, ["store clock", "store search a clock"])
        XCTAssertEqual(unknown.code, 1)
        XCTAssertEqual(unknown.errors, "`nope` is not a spot of the Store. Run `openspot store list` to see each one.\n")
    }

    func testAPushOfASpotThatOnlyTheStoreHasOpensItsPage() async throws {
        let app = FakeRunningApp(missing: ["clock", "nope"])
        let api = CommandAPI(mac: Mac(), places: places, app: app)
        let spot = Spot(id: "mine", name: "Mine", url: spots.spotFile("mine"))
        let background = SpotCaller(spot: spot)
        background.attach(nil, as: SpotCaller.Request(isByPerson: false, message: Message("openspot.system.load")))

        func push(_ id: String, by caller: SpotCaller) async throws -> CommandAnswer {
            try await XCTUnwrap(api.work(for: CommandRequest(arguments: ["spot", "push", id, "cpu"], folder: root.path, caller: caller)))()
        }
        let pressed = try await push("clock", by: SpotCaller(spot: spot))
        let had = try await push("mine", by: SpotCaller(spot: spot))
        let unknown = try await push("nope", by: SpotCaller(spot: spot))
        let unasked = try await push("clock", by: background)

        XCTAssertEqual(pressed, CommandAnswer())
        XCTAssertEqual(had, CommandAnswer())
        XCTAssertEqual(unknown.errors, "Openspot has no spot `nope`. Run `openspot spot list` to see each one.\n")
        XCTAssertEqual(unasked.errors, "Openspot has no spot `clock`. Run `openspot spot list` to see each one.\n")
        let opened = await app.opened
        XCTAssertEqual(opened, ["push clock cpu", "store clock", "push mine cpu", "push nope cpu", "push clock cpu"])
    }

    func testStoreOpenWithAFileShowsTheReviewOfThatSpotFolder() async throws {
        let app = FakeRunningApp()
        let api = CommandAPI(mac: Mac(), places: places, app: app)
        let spot = root.appendingPathComponent("given/clock.spot")
        try FileManager.default.createDirectory(at: spot, withIntermediateDirectories: true)

        let answer = try await XCTUnwrap(api.work(for: CommandRequest(arguments: ["store", "open", "--file", spot.path], folder: root.path)))()
        let link = try await XCTUnwrap(api.work(for: CommandRequest(arguments: ["store", "open", "--file", "https://example.com/clock.spot"], folder: root.path)))()
        let folder = try await XCTUnwrap(api.work(for: CommandRequest(arguments: ["store", "open", "--file", root.path], folder: root.path)))()
        let missing = root.appendingPathComponent("missing").path
        let plain = try await XCTUnwrap(api.work(for: CommandRequest(arguments: ["store", "open", "--file", missing], folder: root.path)))()

        XCTAssertEqual(answer.code, 0, answer.errors)
        XCTAssertEqual(link.code, 0, link.errors)
        XCTAssertEqual(folder.code, 0, folder.errors)
        let opened = await app.opened
        XCTAssertEqual(opened, ["store source \(spot.path)", "store source https://example.com/clock.spot", "store source \(root.path)"])
        XCTAssertEqual(plain.code, 1)
        XCTAssertEqual(plain.errors, "`\(missing)` is not a folder or a link. Give the path of a folder of spots or of one spot folder, an https link to one spot, or a GitHub link.\n")
    }
}
