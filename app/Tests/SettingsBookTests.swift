import XCTest
@testable import OpenspotCore

@MainActor
final class SettingsBookTests: PanelCase {
    private final class Login: @unchecked Sendable {
        var isOn = false
        var reads = 0
    }

    private let accesses = FakeAccesses()
    private let login = Login()

    private static let builtInTheme = Repo.root.appendingPathComponent("app/Themes/openspot.theme/theme.toml")

    private var book: SettingsBook {
        model.settingsBook
    }

    private var config: Config {
        model.files.config.read()
    }

    override func setUp() async throws {
        try await super.setUp()
        let login = login
        let item = LoginItem(isOn: {
            login.reads += 1
            return login.isOn
        }, set: { login.isOn = $0 })
        takeCalls(mac: Mac(accesses: accesses, login: { item }, theme: Self.builtInTheme))
    }

    private func read() async {
        await model.reload()
        await book.read()
    }

    private func land(_ place: String) throws {
        model.openSettings(at: try XCTUnwrap(SettingsPlace(place: place), "no place \(place)"))
    }

    private func row(_ item: String) throws -> SettingRow {
        try XCTUnwrap(book.rows.row(item), "no row \(item)")
    }

    func testASourceShowsBesideTheSearchFieldAmongItsPlacesAndNamesTheAccessItsReadNeeds() async throws {
        try script("tab", toml: "title = 'Tab'\nicon = 'safari'\ndetail = 'Hand the front tab to a spot'\nuses = { attachment = '', context = '', clipboard = '' }\n\n[on]\n\"openspot.panel.open\" = true", "openspot selection read com.apple.Safari")

        await read()

        let standing = try XCTUnwrap(book.spots.standing("tab"))
        XCTAssertEqual(book.rows.settings(of: "tab").search.first?.place, .attachment)
        XCTAssertEqual(SpotPlace(rawValue: "attachment"), .attachment)
        XCTAssertEqual(SpotPlace.attachment.name, "Offer in the search field")
        XCTAssertEqual(standing.accesses, [.accessibility, .automation])
        XCTAssertEqual(try row("tab/attachment").title, "Show beside the search field")
        XCTAssertNil(try row("tab/attachment").detail)
        XCTAssertEqual(SpotPlace.attachment.info, "When you open the panel, what this spot reads appears in the search field. Press Tab to pass it to a spot.")
        XCTAssertEqual(standing.spot.attachmentIcon, .symbol("safari"))
    }

    func testTheFactsHoldEveryAccessSpotRowThemeAndTheAccount() async throws {
        try script("cups", toml: "title = 'Cups'\nuses = { screen = '' }\n[actions.fill]\ntitle = 'Fill'", "openspot screen shot")
        accesses.set(.screen, to: .denied)

        await read()

        XCTAssertEqual(book.access.all.map(\.id), MacAccess.allCases)
        XCTAssertEqual(book.access.access(.screen)?.status, .denied)
        XCTAssertEqual(book.access.access(.screen)?.spots, ["cups"])
        XCTAssertEqual(book.spots.standing("cups")?.readiness, .access)
        XCTAssertEqual(book.spots.standing("cups")?.lock.own, [.screen])
        XCTAssertEqual(book.spots.standing("cups")?.uses.first { $0.id == .screen }?.needs, [.screen])
        XCTAssertEqual(book.spots.standing("cups")?.accesses, [.screen])
        XCTAssertFalse(book.spots.all.contains { $0.id.hasPrefix("openspot/") && $0.spot.settings.isEmpty })
        XCTAssertEqual(try row("openspot/panel-key").kind, .key)
        XCTAssertEqual(try row("openspot/panel-key").value, "ctrl+space")
        XCTAssertEqual(try row("cups/key.fill").title, "Fill")
        XCTAssertEqual(book.looks.first { $0.isUsed }?.id, "Openspot")
        XCTAssertEqual(book.looks.first { $0.id == "Dracula" }?.colours.dark.accent.text, "#BD93F9")
        XCTAssertLessThan(try XCTUnwrap(book.looks.first { $0.id == "Retro Deck" }).layout.radius.card, try XCTUnwrap(book.looks.first { $0.id == "Openspot" }).layout.radius.card)
        XCTAssertEqual(book.account?.signedIn, false)
    }

    func testTheStageOfASpotIsThePictureOfTheOptionItsPersonPicked() async throws {
        try script("notes", toml: "title = 'Notes'\n[settings]\nlook = { type = 'choice', options = ['Paper', 'Ink'], default = 'Paper', pictures = 'looks' }", "echo")
        try script("plain", toml: "title = 'Plain'\n[settings]\nlook = { type = 'choice', options = ['Paper', 'Ink'], default = 'Paper' }", "echo")

        model.openHub()
        await read()
        XCTAssertEqual(shownPicture(of: "notes"), "Paper.jpg")
        XCTAssertNil(shownPicture(of: "plain"))

        await book.set(try row("notes/look"), to: "Ink")
        XCTAssertEqual(shownPicture(of: "notes"), "Ink.jpg")
    }

    private func shownPicture(of spot: String) -> String? {
        guard case .picture(let url)? = model.hub.groups.flatMap(\.items).first(where: { $0.id == spot })?.own?.stage(isPaneShown: true) else { return nil }
        return url.lastPathComponent
    }

    func testAnOpenShowsTheSpotsAndRowsOfTheLoadedSpotsWhileTheSystemReadsWait() async throws {
        try script("cups", toml: "title = 'Cups'\nuses = { screen = '' }\n[actions.fill]\ntitle = 'Fill'", "openspot screen shot")
        accesses.hold(.screen)
        await model.reload()

        model.openSettings()

        try await wait("the spots and rows show") { book.spots.standing("cups") != nil }
        XCTAssertEqual(book.access.access(.screen)?.status, .unread)
        XCTAssertEqual(book.spots.standing("cups")?.readiness, .unread)
        XCTAssertEqual(book.spots.standing("cups")?.accesses, [.screen])
        XCTAssertEqual(try row("cups/key.fill").title, "Fill")
        XCTAssertEqual(try row("openspot/panel-key").value, "ctrl+space")
        XCTAssertEqual(book.access.access(.screen)?.spots, ["cups"])
        accesses.release(.screen)
        try await wait("the spot's status lands") { book.spots.standing("cups")?.readiness != .unread }
    }

    func testTheReadAfterAnOpenKeepsTheSpotsAndTheirRows() async throws {
        try script("cups", toml: "title = 'Cups'\nuses = { screen = '' }\n[actions.fill]\ntitle = 'Fill'", "openspot screen shot")
        try script("tab", toml: "title = 'Tab'\nuses = { attachment = '', context = '' }\n[on]\n\"openspot.panel.open\" = true", "openspot selection read com.apple.Safari")
        await model.reload()
        model.openSettings()
        try await wait("the spots show") { book.spots.standing("tab") != nil }
        let ids = book.spots.all.map(\.id)
        let rows = book.rows.all.filter { $0.spot != ReservedSetting.appSpot }

        await book.read()

        XCTAssertEqual(book.spots.all.map(\.id), ids)
        XCTAssertEqual(book.rows.all.filter { $0.spot != ReservedSetting.appSpot }, rows)
    }

    func testASlowAccessReadHoldsBackOnlyItsOwnMarkWhileTheOtherFactsLand() async throws {
        try script("cups", toml: "title = 'Cups'\nuses = { screen = '' }", "openspot screen shot")
        accesses.hold(.screen)
        accesses.set(.camera, to: .denied)
        await model.reload()

        model.openSettings()

        try await wait("the camera and the login land while the screen read waits") {
            book.access.access(.camera)?.status == .denied && book.rows.row("openspot/login").map { book.value(of: $0) != .unread } == true && book.looks.contains { $0.isUsed }
        }
        XCTAssertEqual(book.access.access(.screen)?.status, .unread)
        XCTAssertEqual(book.rows.row("openspot/login")?.value, "false")

        accesses.release(.screen)

        try await wait("the screen lands") { book.access.access(.screen)?.status != .unread }
        XCTAssertEqual(book.access.access(.screen)?.status, .allowed)
        XCTAssertEqual(book.spots.standing("cups")?.readiness, .ready)
    }

    func testAFocusDuringTheOpensReadAddsNoReadAndALaterFocusReadsThePermissionsAndTheLoginAgain() async throws {
        await model.reload()
        await model.access.lockRead?.value
        model.openHub()
        await model.storeOpening?.value
        try await wait("the arrange's read ends") { !book.isReading }
        let before = accesses.reads.filter { $0 == .screen }.count
        let logins = login.reads
        model.openSettings()
        book.refresh(.outside)
        try await wait("the open's read ends") { !book.isReading }
        XCTAssertEqual(accesses.reads.filter { $0 == .screen }.count, before + 1)
        XCTAssertEqual(login.reads, logins + 1)
        accesses.set(.screen, to: .denied)

        book.refresh(.outside)

        try await wait("the focus's read ends") { !book.isReading }
        XCTAssertEqual(accesses.reads.filter { $0 == .screen }.count, before + 2)
        XCTAssertEqual(login.reads, logins + 2)
        try await wait("the new status shows") { book.access.access(.screen)?.status == .denied }
    }

    func testAKeySetFromOutsideWhileSettingsIsOpenShowsWithNoRead() async throws {
        try script("cups", toml: "title = 'Cups'\n[actions.fill]\ntitle = 'Fill'", "true")
        await model.reload()
        model.openSettings()
        try await wait("the open's read ends") { !book.isReading }

        let answer = await model.runs.api?.answer(SettingCall.setting("cups", "key.fill", to: "cmd+j"), as: "setting set")

        XCTAssertEqual(answer?.code, 0)
        try await wait("the new key shows") { (try? self.row("cups/key.fill"))?.value == "cmd+j" }
    }

    func testTheOpensReadLeavesThePageThePersonWentTo() async throws {
        try script("cups", toml: "title = 'Cups'\n[actions.fill]\ntitle = 'Fill'", "true")
        await model.reload()
        await model.access.lockRead?.value
        model.openSettings(at: .page(.spotOf("cups")))
        try await wait("the spots show") { book.spots.standing("cups") != nil }
        model.openSettingsPage(.top(.look))

        try await wait("the open's read ends") { !book.isReading }

        XCTAssertEqual(model.openPage, .top(.look))
    }

    func testAKeptPlaceTimeStaysAfterTheReadThatFollowsIt() async throws {
        await model.reload()
        model.openSettings()
        try await wait("the open's read ends") { !book.isReading }
        let next = try XCTUnwrap(Config.restoreTimes.map(\.name).last { $0 != config.restoreWithin })

        await book.set(try row("openspot/restore-within"), to: next)

        XCTAssertEqual(try row("openspot/restore-within").value, next)
        XCTAssertEqual(book.value(of: try row("openspot/restore-within")).text, next)
    }

    func testTheSearchRanksRowsByWordsInAnyOrderAsThePanelDoes() async throws {
        try script("cups", toml: "title = 'Cups'\n[actions.fill]\ntitle = 'Fill Cups'\n[actions.later]\ntitle = 'Cups Fill Later'", "")
        await read()

        let found = book.index.rows(matching: SearchQuery(text: "cups fill"), count: .max).rows.map(\.row.item)
        let initials = book.index.rows(matching: SearchQuery(text: "fc"), count: .max).rows.map(\.row.item)

        XCTAssertEqual(found.filter { $0.hasPrefix("cups/key.") }, ["cups/key.later", "cups/key.fill"])
        XCTAssertEqual(initials.filter { $0.hasPrefix("cups/key.") }, ["cups/key.fill"])
    }

    func testASearchForShortcutOrKeyListsEveryShortcut() async throws {
        try script("cups", toml: "title = 'Cups'\n[actions.fill]\ntitle = 'Fill'", "")
        await read()

        let shortcuts = book.index.rows(matching: SearchQuery(text: "shortcut"), count: .max).rows.map(\.row)
        let keys = book.index.rows(matching: SearchQuery(text: "key"), count: .max).rows.map(\.row).filter { $0.kind == .key }

        XCTAssertEqual(Set(shortcuts.map(\.item)), Set(book.rows.all.filter { $0.kind == .key }.map(\.item)))
        XCTAssertTrue(shortcuts.contains { $0.item == "cups/key.fill" })
        XCTAssertEqual(Set(keys.map(\.item)), Set(shortcuts.map(\.item)))
    }

    private func scriptUpdates() throws {
        try "#!/bin/sh\n".writeScript(to: core.appendingPathComponent("openspot.spot/updates.sh"), toml: "title = 'Updates'\n[actions.update]\ntitle = 'Update'")
    }

    func testAClickOnAFoundKeyOfASpotOfTheAppOpensTheKeyboardPageAtItsRow() async throws {
        try scriptUpdates()
        await read()
        model.openHub(at: .settings)
        model.searchHub("update")

        model.choose(["openspot/updates/key.update"])

        XCTAssertEqual(model.hub.selection.picked, "openspot/updates/key.update")
        XCTAssertEqual(model.openPage, .top(.keyboard))
        XCTAssertEqual(book.target, "openspot/updates/key.update")
        XCTAssertTrue(book.keyboardPage.app.contains { $0.item == "openspot/updates/key.update" })
        model.choose(["openspot:general"])
        XCTAssertFalse(book.keyboardPage.app.contains { $0.item == "openspot/updates/key.update" })
    }

    func testAWayInToAKeyOfASpotOfTheAppLandsOnTheKeyboardPage() async throws {
        try scriptUpdates()
        await read()

        try land("row/openspot/updates/key.update")

        XCTAssertEqual(model.openPage, .top(.keyboard))
        XCTAssertEqual(book.target, "openspot/updates/key.update")
    }

    private func scriptAppSpots() throws {
        let folder = core.appendingPathComponent("openspot.spot")
        let wall = "[settings]\nwall = { type = 'bool', title = 'Wall', default = false }"
        try "#!/bin/sh\n".writeScript(to: folder.appendingPathComponent("rooms.sh"), toml: "title = 'Rooms'\nplaces = ['card', 'search']\n\n\(wall)")
        try "#!/bin/sh\n".writeScript(to: folder.appendingPathComponent("maker.sh"), toml: "title = 'Maker'\nedits = 'spots'\n\n\(wall)")
        try "#!/bin/sh\n".writeScript(to: folder.appendingPathComponent("plain.sh"), toml: "title = 'Plain'")
    }

    func testTheSpotsListEachSpotOfTheAppWithSettings() async throws {
        try scriptAppSpots()
        await read()

        model.openHub(at: .spots)

        let own = model.hub.items.filter { $0.id.hasPrefix("openspot/") }
        XCTAssertEqual(own.map(\.title), ["Rooms"])
        XCTAssertEqual(own.first?.own?.location, .openspot)
        XCTAssertEqual(own.first?.own?.canRemove, false)
    }

    func testTheSettingsOfASpotOfTheAppOpenAtItsPageAmongTheSpots() async throws {
        try scriptAppSpots()
        await read()

        for place in ["spot/openspot/rooms", "row/openspot/rooms/wall"] {
            try land(place)

            XCTAssertEqual(model.hub.tab, .spots, place)
            XCTAssertEqual(model.hub.pickedItem?.title, "Rooms", place)
            XCTAssertEqual(model.openPage, .spotOf("openspot/rooms"), place)
        }
    }

    func testTheSearchLeavesOutARowThatNoPageShows() async throws {
        try scriptUpdates()
        try script("cups", toml: "title = 'Cups'", "")
        await read()

        let found = book.index.rows(matching: SearchQuery(text: "alias"), count: .max).rows.map(\.row.item)

        XCTAssertNotNil(book.rows.row("openspot/updates/alias"))
        XCTAssertTrue(found.contains("cups/alias"))
        XCTAssertFalse(found.contains("openspot/updates/alias"))
    }

    func testAPointAtAKeyOfTheMapMarksItsRowAndStaysOnTheKeyboardPage() async throws {
        try script("cups", toml: "title = 'Cups'\n[actions.fill]\ntitle = 'Fill'", "")
        await read()
        try land("keys")
        let row = try XCTUnwrap(book.rows.all.first { $0.item == "cups/key.fill" })

        book.point(at: row)

        XCTAssertEqual(model.openPage, .top(.keyboard))
        XCTAssertEqual(book.target, "cups/key.fill")
    }

    func testItLandsWhereTheWayInAsks() async throws {
        try script("cups", toml: "title = 'Cups'\n[actions.fill]\ntitle = 'Fill'", "")
        await read()

        try land("access/screen")
        XCTAssertEqual(model.openPage, .accessOf(.screen))
        try land("spot/cups")
        XCTAssertEqual(model.openPage, .spotOf("cups"))
        try land("row/cups/key.fill")
        XCTAssertEqual(model.openPage, .spotOf("cups"))
        XCTAssertEqual(book.target, "cups/key.fill")
        try land("row/openspot/panel-key")
        XCTAssertEqual(model.openPage, .top(.keyboard))
        XCTAssertEqual(book.target, "openspot/panel-key")
        try land("keys")
        XCTAssertEqual(model.openPage, .top(.keyboard))
        try land("developer")
        XCTAssertEqual(model.openPage, .top(.servers))
        try land("spot")
        XCTAssertEqual(model.openPage, .general)
        try land("account")
        XCTAssertEqual(model.openPage, .account)
        try land("search/screen")
        XCTAssertEqual(model.hub.search.query, "screen")
    }

    func testTheKeysOfOpenspotAreOnTheKeyboardPageAndItsServersOnTheirOwnPage() async throws {
        await read()

        XCTAssertEqual(book.rows.rows(in: .keyboard).map(\.key), ["panel-key", "fix-key"])
        XCTAssertEqual(book.rows.rows(in: .servers).map(\.key), ["registries", "stores", "channels-server"])
        XCTAssertFalse(book.rows.rows(in: .general).contains { ["registries", "stores", "channels-server"].contains($0.key) })
    }

    func testAStoreAddedInSettingsIsKeptInTheConfigAndRemovedAgain() async throws {
        await read()
        let row = try XCTUnwrap(book.rows.row("openspot/stores"))

        await book.add("wss://relay.test https://blobs.test", to: row)
        let added = model.files.config.read().stores
        await book.remove("wss://relay.test https://blobs.test", from: row)

        XCTAssertEqual(added, [StoreAddress(relay: "wss://relay.test", blossom: "https://blobs.test")])
        XCTAssertEqual(model.files.config.read().stores, [])
    }

    func testTheStoresListTheDefaultFirstWithItsRelayOverItsBlossomAndThenTheAddedOnes() async throws {
        await read()
        let row = try XCTUnwrap(book.rows.row("openspot/stores"))

        await book.add("wss://relay.test https://blobs.test", to: row)
        await read()
        let entries = book.entries(of: try XCTUnwrap(book.rows.row("openspot/stores")))

        XCTAssertEqual(entries.map(\.isDefault), [true, false])
        XCTAssertEqual(entries.last.map { [$0.title, $0.line] }, ["wss://relay.test", "https://blobs.test"])
        XCTAssertEqual(entries.first?.title, model.files.defaultStore(in: model.files.config.read()).relay.absoluteString)
    }

    func testAnOpenStoreReadsAgainWhenAStoreIsAdded() async throws {
        await model.reload()
        model.openHub()
        await model.storeOpening?.value
        await read()
        let store = try XCTUnwrap(model.hubStore)
        try await wait("the store's first read") { store.reads > 0 }
        let before = store.reads

        await book.add("wss://relay.test https://blobs.test", to: try XCTUnwrap(book.rows.row("openspot/stores")))

        try await wait("the store reads again") { store.reads > before }
    }

    func testTheSpotsListEachSpotOnceByName() async throws {
        try script("mugs", toml: "title = 'Mugs'\n[actions.pour]\ntitle = 'Pour'", "")
        try script("cups", toml: "title = 'Cups'\nuses = { screen = '' }\n[actions.fill]\ntitle = 'Fill'", "openspot screen shot")
        accesses.set(.screen, to: .denied)
        await read()

        XCTAssertEqual(book.spots.all.filter { ["cups", "mugs"].contains($0.id) }.map(\.id), ["cups", "mugs"])
        XCTAssertTrue(try XCTUnwrap(book.spots.all.first { $0.id == "cups" }).lacks)
    }

    func testEachPlaceReadsBackFromItsWords() {
        let places: [SettingsPlace] = [.access, .accessOf(.screen), .spotOf("tools/a"), .look, .account, .general, .page(.top(.keyboard)), .row("openspot/panel-key"), .adding("alerts/channels"), .search("screen rec")]

        XCTAssertEqual(places.map { SettingsPlace(place: $0.place) }, places)
        XCTAssertNil(SettingsPlace(place: "access/nothing"))
        XCTAssertNil(SettingsPlace(place: "nowhere"))
        XCTAssertNil(SettingsPlace(place: "search-order"))
        XCTAssertEqual(SettingsPlace(place: "appearance"), .look)
        XCTAssertEqual(SettingsPlace(place: "context-menu"), .page(.top(.contextMenu)))
        XCTAssertEqual(SettingsPlace(place: "privacy"), .access)
        XCTAssertEqual(SettingsPlace(place: "permissions"), .access)
        XCTAssertEqual(SettingsPlace(place: "developer"), .page(.top(.servers)))
        XCTAssertEqual(SettingsPlace(place: "access"), .access)
        XCTAssertEqual(HubBook().page, .overview)
    }

    func testASetWritesThroughSettingSetAndARemovalOfItsValueTakesItAway() async throws {
        try script("cups", toml: "title = 'Cups'\n[actions.fill]\ntitle = 'Fill'", "")
        await read()

        await book.set(try row("openspot/fix-key"), to: "ctrl+option+f")
        await book.set(try row("cups/open"), to: "ctrl+option+k")

        XCTAssertEqual(config.fixKey, Shortcut(text: "ctrl+option+f"))
        XCTAssertEqual(try row("cups/open").value, "ctrl+option+k")
        await book.set(try row("cups/open"), to: "")
        XCTAssertNil(try row("cups/open").value)
    }

    func testAKeptValueOfTrueOrFalseIsASwitchAndAnyOtherIsText() async throws {
        try script("cups", toml: "title = 'Cups'", "")
        for (key, value) in [("display-on", "false"), ("lid-closed", "true"), ("size", "large")] {
            _ = await model.runs.api?.answer(SettingCall.setting("cups", key, to: value), as: "setting set")
        }
        await read()

        XCTAssertEqual(try row("cups/display-on").kind, .toggle)
        XCTAssertEqual(try row("cups/lid-closed").kind, .toggle)
        XCTAssertEqual(try row("cups/size").kind, .text)
    }

    func testAnUndoPutsBackTheValueARowHadAndARedoTakesTheNewOne() async throws {
        try script("cups", toml: "title = 'Cups'\n[settings]\nsize = { type = 'text' }", "")
        await read()
        await book.set(try row("cups/size"), to: "large")
        await read()

        await book.set(try row("cups/size"), to: "small")
        book.undo.undo()

        XCTAssertEqual(book.note?.words, "Undid Size")
        try await wait("the undo puts back large") { book.value(of: (try? row("cups/size"))!) == .text("large") }
        book.undo.redo()
        XCTAssertEqual(book.note?.words, "Redid Size")
        try await wait("the redo takes small again") { book.value(of: (try? row("cups/size"))!) == .text("small") }
    }

    func testAKeyThatTwoTakeCountsEachTimeItIsSetSoItsFieldCanShake() async throws {
        try script("cups", toml: "title = 'Cups'", "")
        try script("mugs", toml: "title = 'Mugs'", "")
        await read()

        await book.set(try row("cups/open"), to: "ctrl+option+k")
        XCTAssertEqual(book.clashes(of: "mugs/open"), 0)
        await book.set(try row("mugs/open"), to: "ctrl+option+k")
        XCTAssertEqual(book.clashes(of: "mugs/open"), 1)
        await book.set(try row("mugs/open"), to: "ctrl+option+j")
        XCTAssertEqual(book.clashes(of: "mugs/open"), 1)
    }

    func testResetToDefaultsRemovesEachValueOfASpotAndOneUndoPutsThemAllBack() async throws {
        try script("cups", toml: "title = 'Cups'\n[settings]\nsize = { type = 'text' }\nhot = { type = 'bool' }", "")
        await read()
        await book.set(try row("cups/size"), to: "large")
        await book.set(try row("cups/hot"), on: true)
        await read()

        await book.reset(spot: "cups")
        XCTAssertEqual(book.note?.words, "Reset Cups to its defaults")
        try await wait("each value is gone") { book.value(of: (try? row("cups/size"))!) == .unset && book.value(of: (try? row("cups/hot"))!) == .unset }
        book.undo.undo()

        try await wait("one undo puts both back") { book.value(of: (try? row("cups/size"))!) == .text("large") && book.value(of: (try? row("cups/hot"))!) == .flag(true) }
    }

    func testResetToDefaultsClearsWhereASpotShowsAndOneUndoPutsItBack() async throws {
        try script("cups", toml: "title = 'Cups'\nplaces = ['card', 'search', 'menubar']", "")
        await read()
        await book.reset(spot: "cups")
        XCTAssertNil(book.note)

        for place in [SpotPlace.search, .menuBar, .desktop] {
            let before = try row("cups/\(place.key)").value == "true"
            await book.set(try row("cups/\(place.key)"), on: !before)
            XCTAssertEqual(config.arrangement.chosen(place, of: "cups"), !before)

            await book.reset(spot: "cups")

            XCTAssertNil(config.arrangement.chosen(place, of: "cups"), place.key)
            XCTAssertEqual(try row("cups/\(place.key)").value, String(before))
            book.undo.undo()
            try await wait("the undo puts back \(place.key)") { config.arrangement.chosen(place, of: "cups") == !before }
            await book.reset(spot: "cups")
        }
    }

    func testATextSettingWithAnActionOfItsNameIsARowThatTheSpotsOwnFormChanges() async throws {
        try script("diary", toml: "title = 'Diary'\n[settings]\nbooks = { type = 'text', title = 'Books' }\n[actions.books]", "")
        await read()

        XCTAssertEqual(try row("diary/books").kind, .form)
        XCTAssertEqual(book.rows.settings(of: "diary").own.flatMap(\.rows).map(\.key), ["books"])
    }

    func testAListOfFilesThatTakesAppsIsARowThatPicksApps() async throws {
        try script("last", toml: "title = 'Last'\n[settings]\nkeep = { type = '[file]', title = 'Apps', takes = ['app'] }", "")
        await read()

        let pick = try row("last/keep").pick
        XCTAssertEqual(try row("last/keep").kind, .files)
        XCTAssertEqual(pick.types, ["com.apple.application-bundle"])
        XCTAssertEqual(pick.start, "/Applications")
        XCTAssertEqual(pick.noun, "App")
        XCTAssertEqual(pick.name(of: "/Applications/Zed.app"), "Zed")
    }

    func testAListOfFoldersPicksFolders() async throws {
        try script("shelf", toml: "title = 'Shelf'\n[settings]\nfolders = { type = '[file]', takes = ['folder'], title = 'Folders' }", "")
        await read()

        let pick = try row("shelf/folders").pick
        XCTAssertEqual(pick.types, ["public.folder"])
        XCTAssertFalse(pick.takesFiles)
        XCTAssertNil(pick.start)
        XCTAssertEqual(pick.noun, "Folder")
        XCTAssertEqual(pick.name(of: "/a/Downloads"), "Downloads")
    }

    func testTheHomeFolderGoesByItsNameInAListOfFolders() {
        let pick = FilePick(takes: ["folder"])

        XCTAssertEqual(pick.name(of: "~"), "Home folder")
        XCTAssertEqual(pick.name(of: "/Users/you", home: "/Users/you"), "Home folder")
        XCTAssertTrue(pick.isHome("~"))
        XCTAssertFalse(pick.isHome("/a/Downloads"))
    }

    func testOnlyASpotThatReadsItsPickedFoldersAndWritesNoneSaysSo() async throws {
        let folders = "{ type = '[file]', takes = ['folder'], writes = false }"
        try script("look", toml: "title = 'Look'\n[settings]\nfolders = \(folders)", "")
        try script("shelf", toml: "title = 'Shelf'\n[settings]\nfolders = '[file]'", "")
        try script("both", toml: "title = 'Both'\nfiles = ['/a']\n[settings]\nfolders = \(folders)", "")
        await read()

        XCTAssertTrue(book.rows.settings(of: "look").onlyReads)
        XCTAssertFalse(book.rows.settings(of: "shelf").onlyReads)
        XCTAssertFalse(book.rows.settings(of: "both").onlyReads)
    }

    func testAListOfFoldersIsARowOfPathsThatAFolderJoinsAndARemovalLeaves() async throws {
        try script("shelf", toml: "title = 'Shelf'\n[settings]\nfolders = { type = '[file]', title = 'Folders' }", "")
        await read()

        await book.add("/a/Downloads", to: try row("shelf/folders"))
        await book.add("/a/Desktop", to: try row("shelf/folders"))
        await book.add("/a/Downloads", to: try row("shelf/folders"))

        XCTAssertEqual(try row("shelf/folders").kind, .files)
        XCTAssertEqual(book.items(of: try row("shelf/folders")), ["/a/Downloads", "/a/Desktop"])
        XCTAssertEqual(book.value(of: try row("shelf/folders")).word, "Downloads, Desktop")
        await book.remove("/a/Downloads", from: try row("shelf/folders"))
        XCTAssertEqual(try row("shelf/folders").value, "/a/Desktop")
        await book.remove("/a/Desktop", from: try row("shelf/folders"))
        XCTAssertNil(try row("shelf/folders").value)
    }

    func testAListOfFoldersASpotWritesToShowsItsDefaultsSaysSoAndStaysEmptyOnceEachIsRemoved() async throws {
        try script("junk", toml: "title = 'Junk'\nfiles = ['/a/one', '/a/two']", "")
        await read()

        XCTAssertEqual(book.items(of: try row("junk/files")), ["/a/one", "/a/two"])
        XCTAssertEqual(try row("junk/files").detail, "Junk reads and changes only these folders, and can move files to the Trash.")
        await book.remove("/a/one", from: try row("junk/files"))
        await book.remove("/a/two", from: try row("junk/files"))

        XCTAssertEqual(book.items(of: try row("junk/files")), [])
        XCTAssertEqual(try row("junk/files").value, "")
    }

    func testAListOfAnyOtherTypeIsARowOfValuesThatAnAddJoinsAndARemovalLeaves() async throws {
        try script("news", toml: "title = 'News'\n[settings]\nfeeds = { type = '[url]', title = 'Feeds' }\ntags = '[text]'", "")
        await read()

        await book.add("https://a.example/feed", to: try row("news/feeds"))
        await book.add("https://b.example/feed", to: try row("news/feeds"))
        await book.add("https://a.example/feed", to: try row("news/feeds"))

        XCTAssertEqual(try row("news/feeds").kind, .list)
        XCTAssertEqual(try row("news/tags").kind, .list)
        XCTAssertEqual(book.items(of: try row("news/feeds")), ["https://a.example/feed", "https://b.example/feed"])
        XCTAssertEqual(book.value(of: try row("news/feeds")).word, "https://a.example/feed, https://b.example/feed")
        await book.remove("https://a.example/feed", from: try row("news/feeds"))
        XCTAssertEqual(try row("news/feeds").value, "https://b.example/feed")
    }

    func testARecordedKeyBecomesTheValueOfItsRow() async throws {
        try script("cups", toml: "title = 'Cups'\n[actions.fill]\ntitle = 'Fill'", "")
        await read()

        book.startRecording(try row("cups/open"))
        XCTAssertTrue(book.record(key: "k", modifiers: ["ctrl", "option"]))

        try await wait("the recorded key") { (try? self.row("cups/open").value) == "ctrl+option+k" }
        XCTAssertNil(book.recording)
    }

    func testAKeyWithNoCommandOptionOrControlKeepsRecordingAndSaysWhy() async throws {
        try script("cups", toml: "title = 'Cups'\n[actions.fill]\ntitle = 'Fill'", "")
        await read()

        book.startRecording(try row("cups/open"))
        XCTAssertTrue(book.record(key: "a", modifiers: ["shift"]))

        XCTAssertEqual(book.recording, "cups/open")
        XCTAssertEqual(book.note?.words, "Add ⌥ or ⌃ to the key")
    }

    func testAKeyOfTheAppsKeepsRecordingAndSaysWhoseItIs() async throws {
        try script("cups", toml: "title = 'Cups'", "")
        await read()

        book.startRecording(try row("cups/open"))
        XCTAssertTrue(book.record(key: "k", modifiers: ["cmd"]))
        XCTAssertEqual(book.recording, "cups/open")
        XCTAssertEqual(book.note?.words, "⌘K belongs to apps. Add ⌥, ⌃ or ⇧ to it")

        XCTAssertTrue(book.record(key: "k", modifiers: ["cmd", "shift"]))
        XCTAssertNil(book.recording)
        try await wait("the recorded key") { (try? self.row("cups/open").value) == "cmd+shift+k" }
    }

    func testAKeyOfASpotInThePanelIsARowThatRecordsOnlyKeysThePanelTakes() async throws {
        try script("cups", toml: "title = 'Cups'", "")
        try script("mugs", toml: "title = 'Mugs'", "")
        try model.files.config.change { $0.arrangement.set(key: ActionKey(text: "cmd+shift+u"), of: "cups") }
        await read()

        XCTAssertEqual(book.rows.panelShortcuts.map(\.item), ["cups/panel-shortcut"])
        XCTAssertEqual(KeyMeaning.listed.map(\.label), ["⌘K", "⌘⏎", "⌘,", "⌘Y", "⌘P", "⌘W", "⌘[", "⌘]"])
        let cups = try row("cups/panel-shortcut")
        XCTAssertEqual(book.value(of: cups).caps, ["⇧", "⌘", "U"])
        XCTAssertFalse(cups.isSpotKey)

        book.startRecording(cups)
        XCTAssertFalse(book.recordTap(.option))
        for (key, modifiers, words) in [
            ("u", ["option"], "In the panel, hold ⌘ with a letter or a digit"), ("k", ["cmd"], "⌘K already works in the panel"),
            ("c", ["cmd"], "⌘C already works in the panel"), ("y", ["cmd", "shift"], "⇧⌘Y is for Timeline")
        ] {
            XCTAssertTrue(book.record(key: key, modifiers: modifiers))
            XCTAssertEqual(book.note?.words, words)
            XCTAssertEqual(book.recording, "cups/panel-shortcut")
        }
        XCTAssertTrue(book.record(key: "j", modifiers: ["cmd"]))
        try await wait("the key in the config") { self.config.arrangement.key(of: "cups") == ActionKey(text: "cmd+j") }

        await read()
        await book.set(try row("mugs/open"), to: "cmd+j")
        XCTAssertEqual(book.rows.clash(of: "mugs/open"), "Also opens Cups in the panel")
        await book.remove(try row("cups/panel-shortcut"))
        XCTAssertNil(config.arrangement.key(of: "cups"))
    }

    func testATappedModifierBecomesTheKeyOfASpotButNotOfTheApp() async throws {
        try script("cups", toml: "title = 'Cups'\n[actions.fill]\ntitle = 'Fill'", "")
        await read()

        book.startRecording(try row("cups/open"))
        XCTAssertTrue(book.recordTap(.option))
        try await wait("the tapped key") { (try? self.row("cups/open").value) == "option" }
        XCTAssertNil(book.recording)

        book.startRecording(try row("openspot/fix-key"))
        XCTAssertFalse(book.recordTap(.option))
        XCTAssertNotNil(book.recording)
    }

    func testAShakeBecomesTheKeyOfASpotButNotOfTheApp() async throws {
        try script("cups", toml: "title = 'Cups'\n[actions.fill]\ntitle = 'Fill'", "")
        await read()

        XCTAssertTrue(try row("cups/open").isSpotKey)
        XCTAssertFalse(try row("openspot/panel-key").isSpotKey)
        book.startRecording(try row("cups/open"))
        XCTAssertTrue(book.recordShake())
        try await wait("the shake") { (try? self.row("cups/open").value) == "shake" }
        XCTAssertNil(book.recording)

        book.startRecording(try row("openspot/panel-key"))
        XCTAssertFalse(book.recordShake())
        XCTAssertNotNil(book.recording)
    }

    func testBackspaceWhileRecordingRemovesTheKeyOfASpotAndOfTheApp() async throws {
        try script("cups", toml: "title = 'Cups'\n[actions.fill]\ntitle = 'Fill'", "")
        await read()
        await book.set(try row("cups/open"), to: "ctrl+option+k")
        await book.set(try row("openspot/fix-key"), to: "ctrl+option+f")

        book.startRecording(try row("cups/open"))
        XCTAssertTrue(book.record(key: "backspace", modifiers: []))
        try await wait("the spot's key removed") { (try? self.row("cups/open").value) == nil }
        book.startRecording(try row("openspot/fix-key"))
        XCTAssertTrue(book.record(key: "backspace", modifiers: []))
        try await wait("the app's key removed") { self.config.fixKey != Shortcut(text: "ctrl+option+f") }
        XCTAssertNil(book.recording)
    }

    func testRemoveTakesAwayASecret() async throws {
        try script("weather", toml: "title = 'Weather'\n[settings]\ntoken = 'secret'", "")
        try model.files.secrets.keep("MARKER-7f3c", key: "token", of: "weather")
        await read()

        await book.remove(try row("weather/token"))

        XCTAssertNil(try model.files.secrets.read()["weather"]?["token"])
        XCTAssertEqual(try row("weather/token").kind, .secret)
        XCTAssertNil(try row("weather/token").value)
    }

    func testASecretTypedInSettingsIsKeptAndAShortOneIsNot() async throws {
        try script("weather", toml: "title = 'Weather'\n[settings]\ntoken = 'secret'", "")
        await read()

        await book.keep(secret: "abc", of: try row("weather/token"))
        await book.keep(secret: "tok-123456", of: try row("weather/token"))

        XCTAssertEqual(model.toasts.queue.map(\.note.words), ["Openspot didn't keep this secret, because it is shorter than \(SecretStore.shortest) characters. Type the whole value."])
        XCTAssertEqual(try model.files.secrets.read()["weather"]?["token"], "tok-123456")
        XCTAssertEqual(try row("weather/token").value, SettingRow.secretValue)
    }

    func testASpotValueThatReadsLikeTheMarkerIsTextAndOnlyAnEmptyAppFlagWaits() {
        let field = SettingRow(spot: "notes", name: "Notes", key: "word", title: "Word", value: "unread", kind: .field, section: nil, icon: "")
        let empty = SettingRow(spot: "notes", name: "Notes", key: "word", title: "Word", value: "", kind: .field, section: nil, icon: "")
        let flag = SettingRow(spot: ReservedSetting.appSpot, name: "Openspot", key: "login", title: "Open at login", value: "", kind: .toggle, section: nil, icon: "")

        XCTAssertEqual(book.value(of: field), .text("unread"))
        XCTAssertNotEqual(book.value(of: empty), .unread)
        XCTAssertEqual(book.value(of: flag), .unread)
    }

    func testAChoiceWithNoValueShowsItsDefault() {
        let row = SettingRow(spot: "notes", name: "Notes", key: "sort", title: "Sort", value: nil, kind: .choice, section: nil, icon: "", options: ["name", "date"], default: "date")

        XCTAssertEqual(book.value(of: row), .text("date"))
    }

    func testAChoiceOfAFewOptionsIsSegmentedAndALoneOrALongerOneIsAMenu() {
        let few = SettingRow(spot: "notes", name: "Notes", key: "sort", title: "Sort", value: nil, kind: .choice, section: nil, icon: "", options: ["a", "b", "c"])
        let many = SettingRow(spot: "notes", name: "Notes", key: "sort", title: "Sort", value: nil, kind: .choice, section: nil, icon: "", options: ["a", "b", "c", "d"])
        let one = SettingRow(spot: "notes", name: "Notes", key: "sort", title: "Sort", value: nil, kind: .choice, section: nil, icon: "", options: ["a"])

        XCTAssertTrue(few.isSegmented)
        XCTAssertFalse(many.isSegmented)
        XCTAssertFalse(one.isSegmented)
    }

    func testAValueReadsAsItsKind() {
        let toggle = SettingRow(spot: "notes", name: "Notes", key: "menubar", title: "Menu bar", value: "true", kind: .toggle, section: nil, icon: "")
        let key = SettingRow(spot: "notes", name: "Notes", key: "open", title: "Open", value: "ctrl+option+k", kind: .key, section: nil, icon: "")
        let secret = SettingRow(spot: "notes", name: "Notes", key: "token", title: "Token", value: SettingRow.secretValue, kind: .secret, section: nil, icon: "")

        XCTAssertTrue(book.value(of: toggle).isOn)
        XCTAssertEqual(book.value(of: key).caps, ["⌃", "⌥", "K"])
        XCTAssertEqual(book.value(of: secret).word, "Set")
    }

    func testAToggleOfTheAppGoesToTheMac() async throws {
        await read()

        await book.set(try row("openspot/login"), to: "true")

        XCTAssertTrue(login.isOn)
    }

    func testAThemeIsUsedThroughThemeUse() async throws {
        await read()

        await book.use(theme: "Dracula")

        XCTAssertEqual(config.theme, "Dracula")
        XCTAssertEqual(book.looks.first { $0.isUsed }?.id, "Dracula")
    }

    func testADuplicateOfAThemeIsYoursAndInUseAndAMoveToTheTrashTakesItAway() async throws {
        await read()

        await book.duplicate(theme: "Dracula")
        let copy = try XCTUnwrap(book.looks.first { $0.isUsed })
        XCTAssertFalse(copy.isBuiltIn)
        XCTAssertEqual(copy.colours, book.looks.first { $0.id == "Dracula" }?.colours)
        await book.delete(theme: copy.id)

        XCTAssertFalse(book.looks.contains { $0.id == copy.id })
        XCTAssertEqual(model.toasts.queue.last?.note.words, "Moved the theme \(copy.id) to the Trash, and switched to the theme Openspot.")
    }

    func testAThemePromptAsksForTheWordsOverTheThemeInUse() async throws {
        await read()
        await book.use(theme: "Dracula")

        let asked = await book.themePrompt(words: "warm sunset colours")
        let prompt = try XCTUnwrap(asked)

        XCTAssertTrue(prompt.contains("its theme Dracula"), prompt)
        XCTAssertTrue(prompt.hasSuffix("<request>\nwarm sunset colours\n</request>"), prompt)
        let empty = await book.themePrompt(words: "")
        XCTAssertNil(empty)
    }

    func testAFailedActSaysWhyInAToast() async throws {
        await read()

        await book.use(theme: "Gone")

        XCTAssertEqual(model.toasts.queue.map(\.note.words), ["There is no theme named Gone. Run `openspot theme list` to see each one."])
        XCTAssertFalse(book.looks.isEmpty)
    }

    func testAllowStartsTheGuidedGrantOfTheSpot() async throws {
        try script("agenda", toml: "title = 'Agenda'\nuses = { calendar = '' }", "openspot calendar events")
        accesses.set(.calendars, to: .denied)
        await read()

        await book.allow("agenda")

        XCTAssertEqual(model.grant?.spot, "agenda")
        XCTAssertEqual(model.grant?.step, .calendars)
        XCTAssertEqual(model.grant?.step?.place, "Privacy & Security › Calendars")
        model.endGrant()
    }

    func testAllowOfAnAccessStartsTheSameGuidedGrantAndKeepsThePage() async throws {
        accesses.set(.screen, to: .denied)
        await read()
        model.openSettings(at: .access)

        await book.allow(access: .screen)

        XCTAssertNil(model.grant?.spot)
        XCTAssertEqual(model.grant?.steps, [.screen])
        XCTAssertEqual(model.openPage, .access)
        model.endGrant()
    }

    func testNewMakesTheAccountAndTheFactsShowIt() async throws {
        await read()

        await book.makeAccount(handle: "tony")

        XCTAssertEqual(book.account?.signedIn, true)
        XCTAssertEqual(book.account?.handle, "tony")
        XCTAssertEqual(try model.files.account.record()?.handle, "tony")
    }

    func testAHandleThatBreaksTheRuleSaysTheRuleInItsStep() async throws {
        await read()

        let failure = await book.makeAccount(handle: "T")

        XCTAssertEqual(failure, AccountHandle.rule)
        XCTAssertTrue(model.toasts.queue.isEmpty)
        XCTAssertNil(try model.files.account.key())
    }

    func testSignOutAsksTouchIDThenRemovesTheKey() async throws {
        _ = try model.files.account.keyMadeOnce()
        await read()

        await book.signOut()

        XCTAssertNil(try model.files.account.key())
        XCTAssertEqual(book.account?.signedIn, false)
        XCTAssertEqual(host.asked, ["sign out of your account"])
    }

    func testAShortcutThatMacOSUsesIsAClash() async throws {
        let spotlight: [String: Any] = ["enabled": true, "value": ["parameters": [32, 49, 1048576], "type": "standard"] as [String: Any]]
        let data = try PropertyListSerialization.data(fromPropertyList: ["AppleSymbolicHotKeys": ["64": spotlight]], format: .binary, options: 0)
        let url = model.files.systemKeys.url
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try data.write(to: url)
        try script("cups", toml: "title = 'Cups'\n[actions.fill]\ntitle = 'Fill'", "")
        await read()

        await book.set(try row("cups/key.fill"), to: "cmd+space")

        XCTAssertEqual(book.rows.clash(of: "cups/key.fill"), "Also opens Spotlight")
    }

    func testThePanelAndTheFactsLeaveOutClashFreeKeysAndMarkClashes() async throws {
        try script("cups", toml: "title = 'Cups'\n[actions.fill]\ntitle = 'Fill'", "")
        try script("mugs", toml: "title = 'Mugs'\n[actions.fill]\ntitle = 'Fill'", "")
        await read()

        await book.set(try row("cups/open"), to: "ctrl+option+k")
        await book.set(try row("mugs/open"), to: "option+ctrl+k")

        XCTAssertEqual(book.rows.clash(of: "cups/open"), "Also opens Mugs")
        XCTAssertEqual(book.rows.clash(of: "mugs/open"), "Also opens Cups")
        XCTAssertNil(book.rows.clash(of: "cups/key.fill"))
    }

    func testTheShortcutMapNamesTheOwnersOfEachKeyUnderEachSetOfModifiers() async throws {
        try script("cups", toml: "title = 'Cups'", "")
        try script("mugs", toml: "title = 'Mugs'", "")
        try script("jars", toml: "title = 'Jars'", "")
        await read()

        await book.set(try row("cups/open"), to: "ctrl+option+k")
        await book.set(try row("mugs/open"), to: "option+ctrl+k")
        await book.set(try row("jars/open"), to: "cmd+shift+j")

        let map = book.rows.shortcutMap
        XCTAssertTrue(Set(map.layers).isSuperset(of: [[.control, .option], [.shift, .command]]))
        let words = { (id: String, layer: Shortcut.Modifiers) in Keyboard.mac.key(id).map { map.use(of: $0, in: layer).words } }
        XCTAssertEqual(words("k", [.control, .option]), "Cups · Open, Mugs · Open")
        XCTAssertEqual(words("j", [.shift, .command]), "Jars · Open")
        XCTAssertEqual(words("j", [.control, .option]), "is free. Click to choose its action.")
    }

    func testAUseSaysTheAccessItNeedsAndMayAskFor() {
        XCTAssertEqual(SpotStanding.UseNeeds(id: .screen, needs: [.screen], maybe: [.camera, .microphone]).needsLine, "Needs Screen Recording · May ask for Camera and Microphone")
        XCTAssertNil(SpotStanding.UseNeeds(id: .clipboard, needs: [], maybe: []).needsLine)
    }

    func testASettingOfOneFileIsPickedAndNotTyped() async throws {
        try script("vault", toml: "title = 'Vault'\n[settings]\nplace = { type = 'file', title = 'Place' }", "")
        await read()

        await book.set(try row("vault/place"), to: "/tmp/Vault")

        XCTAssertEqual(try row("vault/place").kind, .file)
        XCTAssertEqual(book.rows.settings(of: "vault").own.flatMap(\.rows).map(\.key), ["place"])
        XCTAssertEqual(book.value(of: try row("vault/place")).text, "/tmp/Vault")
    }

    func testAFloatIsAShortcutBesideTheOneThatOpensTheSpot() async throws {
        try script("board", toml: "title = 'Board'\nplaces = ['card']", "printf 'item=a\\ntitle=A\\n'")
        await read()

        XCTAssertEqual(book.rows.settings(of: "board").places.map(\.place), [.desktop])
        XCTAssertEqual(book.rows.settings(of: "board").shortcuts.map(\.key), ["open", "float"])
        XCTAssertEqual(try row("board/float").title, "Open at the pointer")
    }

    func testASpotWithOnlyACardHasASwitchForTheSearchButNoneForItsItems() async throws {
        try script("mug", toml: "title = 'Mug'\nplaces = ['card', 'menubar']", "")
        await read()

        XCTAssertEqual(book.rows.settings(of: "mug").places.map(\.place), [.desktop, .menuBar])
        XCTAssertEqual(book.rows.settings(of: "mug").search.map(\.value), ["true"])
        XCTAssertNil(book.rows.row("mug/search-items"))
    }

    func testTheFactsSayWhatAPageShowsSoTheWindowOnlyDrawsIt() async throws {
        try script("cups", toml: "title = 'Cups'\nuses = { screen = '' }\nplaces = ['card', 'menubar']\n[actions.fill]\ntitle = 'Fill'\n[settings]\ncity = 'text'\nkeep = { type = 'bool', title = 'Keep' }", "openspot screen shot")
        accesses.set(.screen, to: .denied)
        await read()
        let cups = try XCTUnwrap(book.spots.standing("cups"))

        XCTAssertEqual(book.rows.settings(of: "cups").own.flatMap(\.rows).map(\.key), ["city", "keep"])
        XCTAssertEqual(book.rows.settings(of: "cups").places.map(\.key), ["openspot.desktop", "menubar"])
        XCTAssertEqual(cups.banner?.title, "Cups needs Screen Recording")
        XCTAssertEqual(cups.banner?.line, "Takes screenshots and screen recordings")
        XCTAssertEqual(cups.lack, "Needs Screen Recording")
        XCTAssertEqual(book.access.needed.map(\.id), [.screen])
        XCTAssertFalse(book.access.unneeded.contains { $0.id == .screen })
        XCTAssertEqual(book.spots.waiting.map(\.id), ["cups"])
        XCTAssertTrue(book.looks.allSatisfy(\.isBuiltIn))
        XCTAssertEqual(Shortcut.caps("cmd+shift+space"), ["⇧", "⌘", "Space"])
        XCTAssertEqual(Shortcut.caps("option+return").joined(), Shortcut(text: "option+return")?.label)
        XCTAssertEqual(Shortcut.caps("option"), ["Option"])
    }

    func testTheCommandRefusesTheKeysOfThePanelThatTheRecorderRefuses() async throws {
        try script("cups", toml: "title = 'Cups'", "")
        await read()

        for (key, words) in [("option+u", "In the panel, hold ⌘ with a letter or a digit"), ("cmd+k", "⌘K already works in the panel"), ("cmd+shift+y", "⇧⌘Y is for Timeline")] {
            let answer = try await callApp(["setting", "set", "--spot", "cups", "panel-shortcut", key])

            XCTAssertEqual(answer.code, 1, key)
            XCTAssertTrue(answer.errors.contains(words), answer.errors)
            XCTAssertNil(config.arrangement.key(of: "cups"))
        }
        let kept = try await callApp(["setting", "set", "--spot", "cups", "panel-shortcut", "cmd+j"])
        XCTAssertEqual(kept.code, 0, kept.errors)
        XCTAssertEqual(config.arrangement.key(of: "cups"), ActionKey(text: "cmd+j"))
    }

    func testASettingTakesOnlyAValueOfItsType() async throws {
        try script("cups", toml: "title = 'Cups'\n[settings]\nsize = { type = 'number' }\nkinds = { type = '[choice]', options = ['a', 'b'] }", "")
        await read()

        for (key, good, bad) in [("size", "4", "big"), ("kinds", "a\nb", "a\nc")] {
            let kept = try await callApp(["setting", "set", "--spot", "cups", key, good])
            XCTAssertEqual(kept.code, 0, kept.errors)
            let refused = try await callApp(["setting", "set", "--spot", "cups", key, bad])

            XCTAssertEqual(refused.code, 1, key)
            XCTAssertTrue(refused.errors.contains("\(key) takes"), refused.errors)
            XCTAssertEqual(config.setting(key, of: "cups"), good)
            let removed = try await callApp(["setting", "set", "--spot", "cups", key, ""])
            XCTAssertEqual(removed.code, 0, removed.errors)
        }
    }

    func testAKeyOfASpotThatIsOffIsNotTaken() async throws {
        try script("cups", toml: "title = 'Cups'", "")
        try script("mugs", toml: "title = 'Mugs'", "")
        await read()
        await book.set(try row("cups/open"), to: "ctrl+option+k")
        await book.set(try row("mugs/open"), to: "ctrl+option+k")
        XCTAssertEqual(book.rows.clash(of: "mugs/open"), "Also opens Cups")

        let off = try await callApp(["setting", "set", "--spot", "cups", "enabled", "false"])
        XCTAssertEqual(off.code, 0, off.errors)
        await read()

        XCTAssertEqual(model.assignedKeys.held.map(\.spot), ["mugs"])
        XCTAssertNil(book.rows.clash(of: "mugs/open"))
    }

    func testASpotTurnedOnTakesItsOwnKeyOnlyWhenNothingElseHasIt() async throws {
        for (name, key) in [("cups", "option+cmd+o"), ("mugs", "cmd+space"), ("jars", "ctrl+option+j")] {
            try script(name, toml: "title = '\(name)'\n[settings]\nfloat = { default = '\(key)' }", "")
        }
        await read()

        for name in ["cups", "mugs", "jars"] {
            let answer = try await callApp(["setting", "set", "--spot", name, "enabled", "true"])
            XCTAssertEqual(answer.code, 0, answer.errors)
        }

        XCTAssertEqual(config.keys.map(\.spot), ["jars"])
    }

    func testAnOptionWithACommaIsOneChoice() async throws {
        try script("cups", toml: "title = 'Cups'\n[settings]\nsize = { type = 'choice', options = ['small, cheap', 'large'] }", "")
        await read()

        XCTAssertEqual(try row("cups/size").choices, ["small, cheap", "large"])
        let list = try await callApp(["setting", "list", "--spot", "cups", "--json"])
        XCTAssertTrue(list.output.contains("small, cheap\""), list.output)
    }
}
