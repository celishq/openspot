import XCTest
@testable import OpenspotCore

@MainActor
final class SoleCommandTests: XCTestCase {
    private var folder: URL!
    private var defaults: UserDefaults!
    private var suite = ""
    private var host: FakeHost!
    private var model: SpotsModel!

    override func setUp() async throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("openspot-sole-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: spots, withIntermediateDirectories: true)
        suite = "openspot-sole-\(UUID().uuidString)"
        defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        host = FakeHost()
        let core = folder.appendingPathComponent("core/openspot.spot", isDirectory: true)
        try FileManager.default.createDirectory(at: core, withIntermediateDirectories: true)
        let files = AppPlaces(
            environment: [
                "OPENSPOT_SPOTS": spots.path, "OPENSPOT_CONFIG": folder.appendingPathComponent("config").path,
                "OPENSPOT_CORE": core.deletingLastPathComponent().path
            ],
            home: folder,
            defaults: defaults
        )
        model = SpotsModel(host: host, files: files, runs: SpotRuns(stopPause: 0.2))
        host.model = model
        model.runs.api = CommandAPI(mac: Mac(), places: files, app: ModelApp(model: model), runs: model.runs)
    }


    override func tearDown() async throws {
        model.quit()
        defaults.removePersistentDomain(forName: suite)
        try? FileManager.default.removeItem(at: folder)
    }

    private var spots: URL {
        folder.appendingPathComponent("spots", isDirectory: true)
    }

    private func script(_ name: String, toml: String) throws {
        try "#!/bin/sh\n\(TestSpot.notify) \"Ran $1\"\n".writeScript(to: spots.spotFile(name), toml: toml)
    }

    private func entry(_ id: String) throws -> SpotsModel.Entry {
        try XCTUnwrap(model.entries.first { $0.id == id })
    }

    func testReturnRunsTheOneCommandAtOnce() async throws {
        try script("dictate", toml: "title = 'Dictate'\n[actions.dictate]\ntitle = 'Dictate'")
        await model.reload()
        model.isShown = true
        model.panelWillShow()

        model.query = "dictate"
        model.selected = try XCTUnwrap(model.visible.firstIndex { $0.id == "dictate" })
        XCTAssertEqual(model.hint, "⏎ Dictate   ⌘, Settings   ⌘K Actions")
        model.run(try entry("dictate"))

        try await wait("the command") { host.confirms == ["Ran dictate"] }
        XCTAssertNil(model.recording)
        XCTAssertNil(model.openSheetID)
        XCTAssertEqual(host.dismissals, 1)
    }

    func testReturnRunsTheOneCommandThatKeepsThePanelOfASpotWithNoSheet() async throws {
        try script("arrange", toml: "title = 'Arrange'\n[actions.edit]\ntitle = 'Arrange'\nclose = false")
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        model.query = "arrange"
        model.selected = try XCTUnwrap(model.visible.firstIndex { $0.id == "arrange" })

        XCTAssertEqual(model.hint, "⏎ Arrange   ⌘, Settings   ⌘K Actions")
        model.runSelected()

        try await wait("the command") { host.confirms == ["Ran edit"] }
        XCTAssertNil(model.openSheetID)
        XCTAssertEqual(host.dismissals, 0)
    }

    func testReturnOnAnActionWithADryRunShowsWhatItWouldDoAndReturnAgainRunsIt() async throws {
        let log = folder.appendingPathComponent("log")
        try """
        #!/bin/sh
        if [ "$(sed -n 's/^input\\.openspot\\.dry-run=//p')" = true ]; then
          echo dry >> '\(log.path)'
          printf 'item=plan\\ntitle=Removes 3 glasses\\n'
        else
          echo "$1" >> '\(log.path)'
        fi
        """.writeScript(to: spots.spotFile("water"), toml: "title = 'Water'\n[actions.reset]\ntitle = 'Reset water'\ndry-run = true")
        let ran = { ((try? String(contentsOf: log, encoding: .utf8)) ?? "").split(separator: "\n").map(String.init) }
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        model.query = "water"
        model.selected = try XCTUnwrap(model.visible.firstIndex { $0.id == "water" })

        model.runSelected()

        try await wait("the dry-run in the sheet") { self.model.openSheetID == "water" && self.model.openItems?.shown.map(\.title) == ["Removes 3 glasses"] }
        XCTAssertEqual(ran(), ["dry"])
        XCTAssertTrue(model.hint.hasPrefix("⏎ Reset water"), model.hint)
        XCTAssertTrue(model.handleSearchKey(ActionKey(name: "return")))
        try await wait("the action itself") { ran() == ["dry", "reset"] }
    }

    func testAnActionWithADryRunInTheMenuShowsWhatItWouldDoInItsSheetAndReturnRunsIt() async throws {
        let log = folder.appendingPathComponent("log")
        try """
        #!/bin/sh
        if [ "$1" = show ]; then
          printf 'item=a\\ntitle=Three glasses\\n'
        elif [ "$(sed -n 's/^input\\.openspot\\.dry-run=//p')" = true ]; then
          echo dry >> '\(log.path)'
          printf 'item=plan\\ntitle=Removes 3 glasses\\n'
        else
          echo "$1" >> '\(log.path)'
        fi
        """.writeScript(to: spots.spotFile("water"), toml: "title = 'Water'\n[actions.reset]\ntitle = 'Reset water'\ndry-run = true\n[actions.drink]\ntitle = 'Drink'\n[on]\n\"openspot.sheet.open\" = true")
        let ran = { ((try? String(contentsOf: log, encoding: .utf8)) ?? "").split(separator: "\n").map(String.init) }
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        model.query = "water"
        model.selected = try XCTUnwrap(model.visible.firstIndex { $0.id == "water" })
        XCTAssertTrue(model.handleKey(ActionKey(name: "k", isCommand: true)))
        let reset = try XCTUnwrap(model.menu?.rows.first { $0.title == "Reset water" }?.action)

        model.run(reset, on: SpotsModel.Target(entry: try entry("water"), item: nil))

        try await wait("the dry-run in the sheet") { self.model.openSheetID == "water" && self.model.openItems?.shown.map(\.title) == ["Removes 3 glasses"] }
        XCTAssertNil(model.menu)
        XCTAssertEqual(ran(), ["dry"])
        XCTAssertTrue(model.hint.hasPrefix("⏎ Reset water"), model.hint)
        XCTAssertTrue(model.handleSearchKey(ActionKey(name: "return")))
        try await wait("the action itself") { ran() == ["dry", "reset"] }
    }

    private func water(_ log: URL) throws {
        try """
        #!/bin/sh
        if [ "$1" = show ]; then
          printf 'item=a\\ntitle=Three glasses\\n\\nbutton=reset\\ntitle=Reset water\\nscope=spot\\n'
        elif [ "$(sed -n 's/^input\\.openspot\\.dry-run=//p')" = true ]; then
          echo dry >> '\(log.path)'
          printf 'item=plan\\ntitle=Removes 3 glasses\\n'
        else
          echo "$1" >> '\(log.path)'
        fi
        """.writeScript(to: spots.spotFile("water"), toml: "title = 'Water'\n[actions.reset]\ntitle = 'Reset water'\ndry-run = true\n[actions.drink]\ntitle = 'Drink'\n[on]\n\"openspot.sheet.open\" = true")
    }

    func testAButtonOfASheetWithADryRunShowsWhatItWouldDoAndReturnRunsIt() async throws {
        let log = folder.appendingPathComponent("log")
        try water(log)
        let ran = { ((try? String(contentsOf: log, encoding: .utf8)) ?? "").split(separator: "\n").map(String.init) }
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        model.press("water")
        try await wait("the sheet") { self.model.openSheetID == "water" && self.model.openItems?.shown.map(\.title) == ["Three glasses"] }
        let sheet = try XCTUnwrap(model.sheets["water"])

        model.run(try XCTUnwrap(sheet.spot.frameActions.first { $0.id == "reset" }), on: SpotsModel.Target(entry: try entry("water"), item: nil))

        try await wait("the dry-run in the sheet") { self.model.openItems?.shown.map(\.title) == ["Removes 3 glasses"] }
        XCTAssertEqual(ran(), ["dry"])
        XCTAssertTrue(model.hint.hasPrefix("⏎ Reset water"), model.hint)
        XCTAssertTrue(model.handleSearchKey(ActionKey(name: "return")))
        try await wait("the action itself") { ran() == ["dry", "reset"] }
    }

    func testASearchRowOfAnActionWithADryRunShowsWhatItWouldDoFirst() async throws {
        let log = folder.appendingPathComponent("log")
        try water(log)
        let ran = { ((try? String(contentsOf: log, encoding: .utf8)) ?? "").split(separator: "\n").map(String.init) }
        await model.reload()
        let sheet = try XCTUnwrap(model.sheets["water"])
        let reset = try XCTUnwrap(sheet.spot.commands.first { $0.id == "reset" }.map(CommandAction.command))

        let answer = try await sheet.launch(reset, search: SearchQuery(text: ""))

        XCTAssertEqual(answer, .stopped)
        try await wait("the dry-run") { ran() == ["dry"] && sheet.list.shown.map(\.title) == ["Removes 3 glasses"] }
        XCTAssertEqual(sheet.dryRun?.title, "Reset water")
        sheet.runDryRun()
        try await wait("the action itself") { ran() == ["dry", "reset"] }
    }

    func testACommandWithConfirmAndNoKeyAsksForASecondReturn() async throws {
        try script("wipe", toml: "title = 'Wipe'\n[actions.wipe]\ntitle = 'Wipe'\nconfirm = 'Press again to wipe'")
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        model.query = "wipe"
        model.selected = try XCTUnwrap(model.visible.firstIndex { $0.id == "wipe" })

        model.run(try entry("wipe"))

        XCTAssertEqual(model.hint, "⏎ Press again to wipe   ⌘, Settings   ⌘K Actions")
        XCTAssertEqual(host.dismissals, 0)
        model.run(try entry("wipe"))
        try await wait("the command") { host.confirms == ["Ran wipe"] }
    }

    func testACommandWithConfirmAsksForASecondPressOfItsCard() async throws {
        try script("wipe", toml: "title = 'Wipe'\n[actions.wipe]\ntitle = 'Wipe'\nconfirm = 'Press again to wipe'")
        _ = try model.files.config.change { $0.assign(.tap(.option), to: "wipe", act: .command("wipe")) }
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        model.query = "wipe"
        model.selected = try XCTUnwrap(model.visible.firstIndex { $0.id == "wipe" })

        model.run(try entry("wipe"))

        XCTAssertEqual(model.hint, "⏎ Press again to wipe   ⌘, Settings   ⌘K Actions")
        XCTAssertEqual(host.dismissals, 0)
        model.run(try entry("wipe"))
        try await wait("the command") { host.confirms == ["Ran wipe"] }
        XCTAssertEqual(model.hint, "⏎ Wipe   ⌘, Settings   ⌘K Actions")
    }

    func testAGlobalKeyOfACommandWithConfirmShowsItsCardAskingAndReturnRunsIt() async throws {
        try script("wipe", toml: "title = 'Wipe'\n[actions.wipe]\ntitle = 'Wipe'\nconfirm = 'Press again to wipe'")
        try script("other", toml: "title = 'Other'\n[actions.other]\ntitle = 'Other'")
        _ = try model.files.config.change { $0.assign(.tap(.option), to: "wipe", act: .command("wipe")) }
        await model.reload()
        let key = try XCTUnwrap(model.assignedKeys.first { $0.spot == "wipe" })

        model.press(key)

        XCTAssertEqual(model.selectedEntry?.id, "wipe")
        XCTAssertEqual(model.hint, "⏎ Press again to wipe   ⌘, Settings   ⌘K Actions")
        XCTAssertEqual(host.shows, 1)
        try await wait("the panel") { self.model.isShown }
        XCTAssertTrue(model.handleSearchKey(ActionKey(name: "return")))
        try await wait("the command") { self.host.confirms == ["Ran wipe"] }
        XCTAssertEqual(host.dismissals, 1)
    }

    func testACommandWithConfirmAsksForASecondPressInTheMenu() async throws {
        try script("wipe", toml: "title = 'Wipe'\n[actions.wipe]\ntitle = 'Wipe'\nconfirm = 'Press again to wipe'\n[actions.keep]\ntitle = 'Keep'\n[on]\n\"openspot.sheet.open\" = true")
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        model.query = "wipe"
        model.selected = try XCTUnwrap(model.visible.firstIndex { $0.id == "wipe" })

        XCTAssertTrue(model.handleKey(ActionKey(name: "k", isCommand: true)))
        let menu = try XCTUnwrap(model.menu)

        XCTAssertEqual(menu.rows.first { $0.title == "Wipe" }?.action?.confirm, "Press again to wipe")
    }

    func testReturnRunsTheOneCommandOfASpotWithRowsAndOpenInTheMenuShowsTheRows() async throws {
        try "#!/bin/sh\ncase \"$1\" in show) printf 'item=one\\ntitle=Hello there\\n\\nitem=two\\ntitle=Second\\n' ;; dictate) \(TestSpot.notify) 'Ran dictate' ;; esac\n"
            .writeScript(to: spots.spotFile("dictate"), toml: "title = 'Dictate'\n[actions.dictate]\ntitle = 'Dictate'\n[on]\n\"openspot.sheet.open\" = true\n\"openspot.app.update\" = true")
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        model.query = "dictate"
        model.selected = try XCTUnwrap(model.visible.firstIndex { $0.id == "dictate" })

        XCTAssertEqual(try entry("dictate").spot.soleCommand, "dictate")
        XCTAssertFalse(try entry("dictate").spot.opensOnReturn)
        XCTAssertEqual(model.hint, "⏎ Dictate   ⌘, Settings   ⌘K Actions")
        XCTAssertTrue(model.handleKey(ActionKey(name: "k", isCommand: true)))
        let menu = try XCTUnwrap(model.menu)
        XCTAssertEqual(menu.rows.map(\.title), ["Dictate", "Open", "Hide from Search"])
        model.closeMenu()

        model.run(.open, on: SpotsModel.Target(entry: try entry("dictate"), item: nil))
        try await wait("its own rows") { model.openItems?.shown.map(\.run) == ["one", "two"] }
        XCTAssertEqual(model.openSheetID, "dictate")
        model.closeSheet(moving: false)

        model.runSelected()
        try await wait("the command") { host.confirms == ["Ran dictate"] }
        XCTAssertNil(model.recording)
    }

    func testAKeyRowSaysSetUntilItHasAKeyAndChangeAfter() {
        let spot = Spot(id: "d", name: "d", url: URL(fileURLWithPath: "/d.sh"))
        let unset = Frame(text: "field=key:d:d\ntitle=Dictate\ntype=shortcut\n").items.first
        let set = Frame(text: "field=key:d:d\ntitle=Dictate\ntype=shortcut\nvalue=option\n").items.first

        XCTAssertEqual(ActionMenu(spot: spot, item: unset)?.rows.first?.title, "Set")
        XCTAssertEqual(ActionMenu(spot: spot, item: set)?.rows.first?.title, "Change")
    }

    func testARowThatSaysCloseFalseNamesItsEnterAndKeepsThePanelOpen() async throws {
        try "#!/bin/sh\ncase \"$1\" in show) printf 'button=press\\ntitle=Copy\\n\\nitem=model\\ntitle=Download\\nclose=false\\n\\nbutton=press\\nparent=model\\ntitle=Download\\n\\nitem=text\\ntitle=Hello\\n' ;; esac\n"
            .writeScript(to: spots.spotFile("get"), toml: "title = 'Get'")
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        model.run(try entry("get"))
        try await wait("the rows") { model.openItems?.shown.count == 2 }

        XCTAssertEqual(model.hint.components(separatedBy: "   ").first, "⏎ Download")
        model.runSelectedItem()

        XCTAssertEqual(host.dismissals, 0)
        model.moveItemLine(by: 1)
        XCTAssertEqual(model.hint.components(separatedBy: "   ").first, "⏎ Copy")
        model.runSelectedItem()
        try await wait("the close") { self.host.dismissals == 1 }
    }

    func testASheetWithATreeAndNoSearchFieldShowsOnlyItsOwnItemsOnOpen() async throws {
        try "#!/bin/sh\ncase \"$1\" in show) printf 'frame=\\nclass=gap-inner\\n\\nbox=list\\nrole=list\\n\\nitem=whisper\\nparent=list\\ntitle=Download\\npin=top\\n' ;; esac\n"
            .writeScript(to: spots.spotFile("dictate"), toml: "title = 'Dictate'\n[actions.dictate]\ntitle = 'Dictate'\n[on]\n\"openspot.sheet.open\" = true")
        await model.reload()
        model.isShown = true
        model.panelWillShow()

        model.run(.open, on: SpotsModel.Target(entry: try entry("dictate"), item: nil))

        try await wait("the rows") { model.openItems?.shown.count == 1 }
        XCTAssertEqual(model.openItems?.shown.map(\.run), ["whisper"])
        XCTAssertEqual(model.openItems?.search, .off)
        XCTAssertEqual(model.sheets["dictate"]?.top.hasField, false)
    }

    func testAnOpenKeyOfASpotWithOneCommandRunsTheCommandAtOnce() async throws {
        try script("dictate", toml: "title = 'Dictate'\n[actions.dictate]\ntitle = 'Dictate'")
        await model.reload()
        let open = GlobalKey(spot: "dictate", act: .open, trigger: .key(try XCTUnwrap(Shortcut(text: "ctrl+option+d"))))

        model.press(open)

        XCTAssertEqual(host.shows, 0)
        XCTAssertNil(model.recording)
        try await wait("the command") { host.confirms == ["Ran dictate"] }
    }

    func testAKeyRecordedOnARowThatStaysOpenKeepsThePanelOpen() async throws {
        try "#!/bin/sh\ncase \"$1\" in show) printf 'field=k\\ntitle=Key\\ntype=shortcut\\nclose=false\\n' ;; esac\n".writeScript(to: spots.spotFile("keys"), toml: "")
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        model.press("keys")
        try await wait("the key row") { model.openItems?.shown.first?.run == "k" }

        model.toggleRecording(id: "k")
        model.record(code: 0, modifiers: [.control, .option])

        XCTAssertNil(model.recording)
        XCTAssertEqual(host.dismissals, 0)
        XCTAssertEqual(model.openSheetID, "keys")
    }

    func testAnOpenKeyOfACommandWithConfirmShowsItsCardAskingAndReturnRunsIt() async throws {
        try script("wipe", toml: "title = 'Wipe'\n[actions.wipe]\ntitle = 'Wipe'\nconfirm = 'Press again to wipe'")
        _ = try model.files.config.change { $0.assign(.tap(.option), to: "wipe", act: .command("wipe")) }
        await model.reload()

        model.press(GlobalKey(spot: "wipe", act: .open, trigger: .key(try XCTUnwrap(Shortcut(text: "ctrl+option+w")))))

        XCTAssertEqual(host.shows, 1)
        XCTAssertEqual(model.hint, "⏎ Press again to wipe   ⌘, Settings   ⌘K Actions")
        try await wait("the panel") { self.model.isShown }
        XCTAssertTrue(model.handleSearchKey(ActionKey(name: "return")))
        try await wait("the command") { host.confirms == ["Ran wipe"] }
    }
}
