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

    private static let builtInTheme = URL(fileURLWithPath: #filePath).deletingLastPathComponent().deletingLastPathComponent().appendingPathComponent("Themes/openspot.theme/theme.toml")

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
        model.runs.api = CommandAPI(mac: Mac(accesses: accesses, login: { item }, theme: Self.builtInTheme), places: model.files, app: ModelApp(model: model), runs: model.runs)
    }

    private func read() async {
        await model.reload()
        await book.read()
    }

    private func land(_ place: String) throws {
        book.land(try XCTUnwrap(SettingsPlace(place: place), "no place \(place)"))
    }

    private func row(_ item: String) throws -> SettingRow {
        try XCTUnwrap(book.rows.row(item), "no row \(item)")
    }

    func testASourceShowsBesideTheSearchFieldAmongItsPlacesAndNamesTheAccessItsReadNeeds() async throws {
        try script("tab", toml: "title = 'Tab'\nicon = 'safari'\ndetail = 'Hand the front tab to a spot'\nuses = { attachment = '', context = '', clipboard = '' }\n\n[on]\n\"openspot.panel.open\" = true", "openspot selection read com.apple.Safari")

        await read()

        let standing = try XCTUnwrap(book.spots.standing("tab"))
        XCTAssertEqual(book.rows.groups(of: "tab").first { $0.id == SettingRows.placesGroup }?.rows.first?.key, "attachment")
        XCTAssertEqual(SpotPlace(rawValue: "attachment"), .attachment)
        XCTAssertEqual(SpotPlace.attachment.name, "Search Field")
        XCTAssertEqual(standing.accesses, [.accessibility, .automation])
        XCTAssertEqual(try row("tab/attachment").title, "Show beside the search field")
        XCTAssertNil(try row("tab/attachment").detail)
        XCTAssertEqual(SpotPlace.attachment.info, "When you open the panel, what this spot reads appears in the search field. Press Tab to pass it to a spot.")
        XCTAssertEqual(standing.spot.attachmentLook, .symbol("safari"))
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
        XCTAssertEqual(book.spots.standing("cups")?.accesses, [.screen, .camera, .microphone, .input])
        XCTAssertFalse(book.spots.all.contains { $0.id.hasPrefix("openspot/") && $0.spot.settings.isEmpty })
        XCTAssertEqual(try row("openspot/panel-key").kind, .key)
        XCTAssertEqual(try row("openspot/panel-key").value, "ctrl+space")
        XCTAssertEqual(try row("cups/key.fill").title, "Fill")
        XCTAssertEqual(book.looks.first { $0.isUsed }?.id, "Openspot")
        XCTAssertEqual(book.looks.first { $0.id == "Dracula" }?.colours.dark.accent.text, "#BD93F9")
        XCTAssertLessThan(try XCTUnwrap(book.looks.first { $0.id == "Retro Deck" }).layout.radius.card, try XCTUnwrap(book.looks.first { $0.id == "Openspot" }).layout.radius.card)
        XCTAssertEqual(book.account?.signedIn, false)
    }

    func testAnOpenShowsTheSpotsAndRowsOfTheLoadedSpotsWhileTheSystemReadsWait() async throws {
        try script("cups", toml: "title = 'Cups'\nuses = { screen = '' }\n[actions.fill]\ntitle = 'Fill'", "openspot screen shot")
        accesses.hold(.screen)
        await model.reload()

        model.openSettings()

        try await wait("the spots and rows show") { book.spots.standing("cups") != nil }
        XCTAssertEqual(book.access.access(.screen)?.status, .unread)
        XCTAssertEqual(book.spots.standing("cups")?.readiness, .unread)
        XCTAssertEqual(book.spots.standing("cups")?.accesses, [.screen, .camera, .microphone, .input])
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
        await model.lockRead?.value
        let before = accesses.reads.filter { $0 == .screen }.count
        model.openSettings()
        book.refresh(.outside)
        try await wait("the open's read ends") { !book.isReading }
        XCTAssertEqual(accesses.reads.filter { $0 == .screen }.count, before + 1)
        XCTAssertEqual(login.reads, 1)
        accesses.set(.screen, to: .denied)

        book.refresh(.outside)

        try await wait("the focus's read ends") { !book.isReading }
        XCTAssertEqual(accesses.reads.filter { $0 == .screen }.count, before + 2)
        XCTAssertEqual(login.reads, 2)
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
        await model.lockRead?.value
        model.openSettings(at: .page(.spotOf("cups")))
        try await wait("the spots show") { book.spots.standing("cups") != nil }
        book.go(.top(.look))

        try await wait("the open's read ends") { !book.isReading }

        XCTAssertEqual(book.page, .top(.look))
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

    func testTheSearchFindsAccessesSpotsAndRowsByTheirFoldedWords() async throws {
        try script("cups", toml: "title = 'Café Cups'\n[actions.fill]\ntitle = 'Fill'", "")
        await read()

        let found = book.index.matching("CAFE")
        let screen = book.index.matching("screen rec")

        XCTAssertEqual(found.standings.map(\.id), ["cups"])
        XCTAssertEqual(screen.accesses.map(\.id), [.screen])
        XCTAssertTrue(book.index.matching("zzz-none").isEmpty)
    }

    func testTheSearchRanksRowsByWordsInAnyOrderAsThePanelDoes() async throws {
        try script("cups", toml: "title = 'Cups'\n[actions.fill]\ntitle = 'Fill Cups'\n[actions.later]\ntitle = 'Cups Fill Later'", "")
        await read()

        let found = book.index.matching("cups fill").rows.map(\.item)
        let initials = book.index.matching("fc").rows.map(\.item)

        XCTAssertEqual(found.filter { $0.hasPrefix("cups/key.") }, ["cups/key.later", "cups/key.fill"])
        XCTAssertEqual(initials.filter { $0.hasPrefix("cups/key.") }, ["cups/key.fill"])
    }

    func testASearchForShortcutOrKeyListsEveryShortcut() async throws {
        try script("cups", toml: "title = 'Cups'\n[actions.fill]\ntitle = 'Fill'", "")
        await read()

        let shortcuts = book.index.matching("shortcut").rows
        let keys = book.index.matching("key").rows.filter { $0.kind == .key }

        XCTAssertEqual(Set(shortcuts.map(\.item)), Set(book.rows.all.filter { $0.kind == .key }.map(\.item)))
        XCTAssertTrue(shortcuts.contains { $0.item == "cups/key.fill" })
        XCTAssertEqual(Set(keys.map(\.item)), Set(shortcuts.map(\.item)))
    }

    func testAPointAtAKeyOfTheMapMarksItsRowAndStaysOnTheKeyboardPage() async throws {
        try script("cups", toml: "title = 'Cups'\n[actions.fill]\ntitle = 'Fill'", "")
        await read()
        try land("keys")
        let row = try XCTUnwrap(book.rows.all.first { $0.item == "cups/key.fill" })

        book.point(at: row)

        XCTAssertEqual(book.page, .top(.keyboard))
        XCTAssertEqual(book.target, "cups/key.fill")
    }

    func testItLandsWhereTheWayInAsks() async throws {
        try script("cups", toml: "title = 'Cups'\n[actions.fill]\ntitle = 'Fill'", "")
        await read()

        try land("access/screen")
        XCTAssertEqual(book.page, .accessOf(.screen))
        try land("spot/cups")
        XCTAssertEqual(book.page, .spotOf("cups"))
        try land("row/cups/key.fill")
        XCTAssertEqual(book.page, .spotOf("cups"))
        XCTAssertEqual(book.target, "cups/key.fill")
        try land("row/openspot/panel-key")
        XCTAssertEqual(book.page, .top(.keyboard))
        XCTAssertEqual(book.target, "openspot/panel-key")
        try land("keys")
        XCTAssertEqual(book.page, .top(.keyboard))
        try land("developer")
        XCTAssertEqual(book.page, .general)
        try land("spot")
        XCTAssertEqual(book.page, .general)
        try land("account")
        XCTAssertEqual(book.page, .account)
        try land("search/screen")
        XCTAssertEqual(book.query, "screen")
    }

    func testSettingsOpensOnGeneralWithTheSectionsInTheirOrder() {
        XCTAssertEqual(SettingsBook().page, .general)
        XCTAssertEqual(SettingsPage.Section.allCases, [.attention, .general, .keyboard, .look, .access, .contextMenu])
        XCTAssertEqual(SettingsPage.Section.look.title, "Appearance")
        XCTAssertEqual(SettingsPlace(place: "appearance"), .look)
        XCTAssertEqual(SettingsPlace(place: "context-menu"), .page(.top(.contextMenu)))
        XCTAssertEqual(SettingsPage.Section.access.title, "Privacy")
        XCTAssertEqual(SettingsPlace(place: "privacy"), .access)
        XCTAssertEqual(SettingsPlace(place: "access"), .access)
    }

    func testASpotPageShowsItsOwnSettingsThenWhereItShowsThenItsKeys() async throws {
        try script("cups", toml: "title = 'Cups'\nplaces = ['card', 'menubar']\n[settings]\nsize = { type = 'text' }", "")
        await read()

        XCTAssertEqual(book.rows.groups(of: "cups").map(\.id), [SettingRows.ownGroup, SettingRows.placesGroup, SettingRows.keysGroup])
    }

    func testTheKeysOfOpenspotAreOnTheKeyboardPageAndItsDeveloperRowsOnGeneral() async throws {
        await read()

        XCTAssertEqual(book.rows.rows(in: .keyboard).map(\.key), ["panel-key", "fix-key"])
        XCTAssertEqual(book.rows.groups(in: .general).last?.id, "Developer")
        XCTAssertEqual(book.rows.groups(in: .general).last?.rows.map(\.key), ["slow", "registries"])
    }

    func testASpotPageMarksItsRowAndAnAccessPageKeepsTheMarkItCameFrom() async throws {
        try script("cups", toml: "title = 'Cups'\nuses = { screen = '' }", "openspot screen shot")
        await read()
        book.land(.general)

        book.go(.spotOf("cups"))
        XCTAssertEqual(book.mark, .spotOf("cups"))
        XCTAssertEqual(book.title, "Cups")
        book.go(.accessOf(.screen))
        XCTAssertEqual(book.mark, .spotOf("cups"))
        XCTAssertEqual(book.title, "Cups › \(MacAccess.screen.title)")
        book.go(.access)
        book.go(.accessOf(.screen))

        XCTAssertEqual(book.mark, .access)
        XCTAssertEqual(book.title, "Privacy › \(MacAccess.screen.title)")
        book.goBack()
        book.goBack()
        XCTAssertEqual(book.mark, .spotOf("cups"))
    }

    func testTheSidebarListsEachSpotOnceByNameAndASearchNarrowsIt() async throws {
        try script("mugs", toml: "title = 'Mugs'\n[actions.pour]\ntitle = 'Pour'", "")
        try script("cups", toml: "title = 'Cups'\nuses = { screen = '' }\n[actions.fill]\ntitle = 'Fill'", "openspot screen shot")
        accesses.set(.screen, to: .denied)
        await read()

        XCTAssertEqual(book.shownSpots.filter { ["cups", "mugs"].contains($0.id) }.map(\.id), ["cups", "mugs"])
        XCTAssertTrue(try XCTUnwrap(book.shownSpots.first { $0.id == "cups" }).lacks)
        book.search("pour")

        XCTAssertEqual(book.shownSpots.map(\.id), ["mugs"])
        book.search("")
        XCTAssertGreaterThan(book.shownSpots.count, 1)
    }

    func testEachPlaceReadsBackFromItsWords() {
        let places: [SettingsPlace] = [.access, .accessOf(.screen), .spotOf("tools/a"), .look, .account, .general, .page(.top(.keyboard)), .row("openspot/panel-key"), .search("screen rec")]

        XCTAssertEqual(places.map { SettingsPlace(place: $0.place) }, places)
        XCTAssertNil(SettingsPlace(place: "access/nothing"))
        XCTAssertNil(SettingsPlace(place: "nowhere"))
    }

    func testBackAndForwardWalkThePagesSeen() async throws {
        await read()
        book.land(.access)

        book.go(.top(.keyboard))
        book.go(.look)
        book.goBack()
        XCTAssertEqual(book.page, .top(.keyboard))
        book.goForward()

        XCTAssertEqual(book.page, .look)
        XCTAssertEqual(book.trail.back.map(\.page), [.access, .top(.keyboard)])
    }

    func testBackReturnsToTheVisitThatWasLeftAndAFreshGoIsANewVisit() async throws {
        await read()
        book.land(.access)
        let first = book.trail.now.visit

        book.go(.top(.keyboard))
        XCTAssertNotEqual(book.trail.now.visit, first)
        book.goBack()
        XCTAssertEqual(book.trail.now.visit, first)
        book.go(.top(.keyboard))

        XCTAssertNotEqual(book.trail.now.visit, first)
        XCTAssertEqual(Set([first, book.trail.back.last?.visit]).count, 1)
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

        try await wait("the undo puts back large") { book.value(of: (try? row("cups/size"))!) == .text("large") }
        book.undo.redo()
        try await wait("the redo takes small again") { book.value(of: (try? row("cups/size"))!) == .text("small") }
    }

    func testAnUndoAndARedoSayWhatTheyChanged() async throws {
        try script("cups", toml: "title = 'Cups'\n[settings]\nsize = { type = 'text' }", "")
        await read()

        await book.set(try row("cups/size"), to: "small")
        book.undo.undo()
        XCTAssertEqual(book.note?.words, "Undid Size")
        book.undo.redo()
        XCTAssertEqual(book.note?.words, "Redid Size")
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

    func testOpeningTheFirstResultGoesToTheFirstThingTheResultsShow() async throws {
        try script("cups", toml: "title = 'Cups'\n[settings]\nsize = { type = 'text' }", "")
        await read()

        book.search("size")
        book.openFirst()

        XCTAssertEqual(book.page, .spotOf("cups"))
        XCTAssertEqual(book.target, "cups/size")
        XCTAssertEqual(book.query, "")
    }

    func testSettingsHasNoPageOfItsOwnForTheSearch() {
        XCTAssertNil(SettingsPlace(place: "search-order"))
    }

    func testATextSettingWithAnActionOfItsNameIsARowThatTheSpotsOwnFormChanges() async throws {
        try script("diary", toml: "title = 'Diary'\n[settings]\nbooks = { type = 'text', title = 'Books' }\n[actions.books]", "")
        await read()

        XCTAssertEqual(try row("diary/books").kind, .form)
        XCTAssertEqual(book.rows.groups(of: "diary").first?.rows.map(\.key), ["books"])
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
        XCTAssertEqual(try row("junk/files").detail, "Junk writes only to these folders and the Trash.")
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
        XCTAssertEqual(book.note?.words, "Add ⌘, ⌥ or ⌃ to the key")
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
    }

    func testAThemePromptWithNoWordsAsksForThemAndCopiesNothing() async throws {
        await read()

        let asked = await book.themePrompt(words: "")

        XCTAssertNil(asked)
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
        book.land(.access)

        await book.allow(access: .screen)

        XCTAssertNil(model.grant?.spot)
        XCTAssertEqual(model.grant?.steps, [.screen])
        XCTAssertEqual(book.page, .access)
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

    func testThePanelAndTheFactsLeaveOutClashFreeKeysAndMarkClashes() async throws {
        try script("cups", toml: "title = 'Cups'\n[actions.fill]\ntitle = 'Fill'", "")
        try script("mugs", toml: "title = 'Mugs'\n[actions.fill]\ntitle = 'Fill'", "")
        await read()

        await book.set(try row("cups/open"), to: "ctrl+option+k")
        await book.set(try row("mugs/open"), to: "option+ctrl+k")

        XCTAssertEqual(book.rows.clashing, ["cups/open", "mugs/open"])
        XCTAssertEqual(book.rows.clash(of: "cups/open"), "Also Mugs · Open")
        XCTAssertNil(book.rows.clash(of: "cups/key.fill"))
    }

    func testTheKeyMapNamesTheOwnersOfEachKeyUnderEachSetOfModifiers() async throws {
        try script("cups", toml: "title = 'Cups'", "")
        try script("mugs", toml: "title = 'Mugs'", "")
        try script("jars", toml: "title = 'Jars'", "")
        await read()

        await book.set(try row("cups/open"), to: "ctrl+option+k")
        await book.set(try row("mugs/open"), to: "option+ctrl+k")
        await book.set(try row("jars/open"), to: "cmd+shift+j")

        let map = book.rows.keyMap
        XCTAssertTrue(Set(map.marks).isSuperset(of: ["⌃⌥", "⇧⌘"]))
        XCTAssertEqual(map.owners(of: "K", with: "⌃⌥").map(\.name).sorted(), ["Cups", "Mugs"])
        XCTAssertEqual(map.owners(of: "J", with: "⇧⌘").map(\.name), ["Jars"])
        XCTAssertEqual(map.owners(of: "J", with: "⌃⌥"), [])
    }

    func testAUseSaysTheAccessItNeedsAndMayAskFor() {
        XCTAssertEqual(SpotStanding.UseNeeds(id: .screen, needs: [.screen], maybe: [.camera, .microphone]).needsLine, "Needs Screen Recording · May ask for Camera and Microphone")
        XCTAssertNil(SpotStanding.UseNeeds(id: .clipboard, needs: [], maybe: []).needsLine)
    }

    func testFloatIsAPlaceBesideTheWindowWithItsKeyUnderIt() async throws {
        try script("board", toml: "title = 'Board'\nplaces = ['card']", "printf 'item=a\\ntitle=A\\n'")
        await read()

        let groups = book.rows.groups(of: "board")
        XCTAssertEqual(groups.map(\.id), ["Where It Shows", "Shortcuts"])
        XCTAssertEqual(groups[1].rows.map(\.key), ["open"])
        XCTAssertEqual(groups[0].rows.map(\.key), ["window", "float"])
        XCTAssertEqual(groups[0].rows.map(\.title), ["Open in a window", "Float at the pointer"])
        XCTAssertEqual(groups[0].rows.map(\.kind), [.toggle, .key])
    }

    func testTheFactsSayWhatAPageShowsSoTheWindowOnlyDrawsIt() async throws {
        try script("cups", toml: "title = 'Cups'\nuses = { screen = '' }\nplaces = ['card', 'menubar']\n[actions.fill]\ntitle = 'Fill'\n[settings]\ncity = 'text'\nkeep = { type = 'bool', title = 'Keep' }", "openspot screen shot")
        accesses.set(.screen, to: .denied)
        await read()
        let cups = try XCTUnwrap(book.spots.standing("cups"))

        XCTAssertEqual(book.rows.groups(of: "cups").map(\.id), ["Settings", "Where It Shows", "Shortcuts"])
        XCTAssertEqual(book.rows.groups(of: "cups")[0].rows.map(\.key), ["city", "keep"])
        XCTAssertEqual(book.rows.groups(of: "cups")[1].rows.map(\.key), ["menubar"])
        XCTAssertEqual(cups.banner?.title, "Cups needs permission")
        XCTAssertEqual(cups.banner?.line, "It would like to record your screen.")
        XCTAssertEqual(cups.lack, "Needs Screen Recording")
        XCTAssertEqual(book.access.needed.map(\.id), [.screen])
        XCTAssertFalse(book.access.unneeded.contains { $0.id == .screen })
        XCTAssertEqual(book.spots.waiting.map(\.id), ["cups"])
        XCTAssertTrue(book.looks.allSatisfy(\.isBuiltIn))
        XCTAssertEqual(Shortcut.caps("cmd+shift+space"), ["⇧", "⌘", "Space"])
    }
}
