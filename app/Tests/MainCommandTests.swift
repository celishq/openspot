import XCTest
@testable import OpenspotCore

@MainActor
final class MainCommandTests: PanelCase {
    override func setUp() async throws {
        try await super.setUp()
        try FileManager.default.createDirectory(at: core.appendingPathComponent("openspot.spot", isDirectory: true), withIntermediateDirectories: true)
        takeCalls()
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
        model.selection = .card(try XCTUnwrap(model.visible.firstIndex { $0.id == "dictate" }))
        XCTAssertEqual(model.hint.text, "⏎ Dictate   ⌘, Settings   ⌘K Actions")
        model.run(try entry("dictate"))

        try await wait("the command") { host.confirms == ["Ran dictate"] }
        XCTAssertNil(model.recording)
        XCTAssertNil(model.openSheetID)
        XCTAssertEqual(host.dismissals, 1)
    }

    func testReturnShowsTheFormThatTheOneCommandPrintsBeforeItRuns() async throws {
        try "#!/bin/sh\ncase \"$1\" in show) printf 'item=one\\ntitle=Berlin\\n' ;; plan) grep -q '^input.hour=.' || { printf 'form=plan\\ntitle=Plan a call\\n\\nfield=hour\\ntitle=Hour\\ntype=number\\n'; exit 0; }; \(TestSpot.notify) 'Ran plan' ;; esac\n"
            .writeScript(to: spots.spotFile("cities"), toml: "title = 'Cities'\n[actions.plan]\ntitle = 'Plan a call'\ninputs.hour = 'number'\n\(TestSpot.sheet)")
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        model.query = "cities"
        model.selection = .card(try XCTUnwrap(model.visible.firstIndex { $0.id == "cities" }))

        model.runSelected()

        try await wait("the form") { self.model.form?.draft.form.title == "Plan a call" }
        XCTAssertEqual(model.form?.draft.form.fields.map(\.name), ["hour"])
        XCTAssertEqual(host.confirms, [])
    }

    func testReturnRunsTheOneCommandThatKeepsThePanelOfASpotWithNoSheet() async throws {
        try script("arrange", toml: "title = 'Arrange'\n[actions.edit]\ntitle = 'Arrange'\nclose = false")
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        model.query = "arrange"
        model.selection = .card(try XCTUnwrap(model.visible.firstIndex { $0.id == "arrange" }))

        XCTAssertEqual(model.hint.text, "⏎ Arrange   ⌘, Settings   ⌘K Actions")
        model.runSelected()

        try await wait("the command") { host.confirms == ["Ran edit"] }
        XCTAssertNil(model.openSheetID)
        XCTAssertEqual(host.dismissals, 0)
    }

    func testReturnRunsTheFirstOfSeveralCommandsOfASpotWithNoSheetAndTheMenuListsTheRest() async throws {
        try script("move", toml: "title = 'Move'\n[actions.place]\ntitle = 'Place Window'\n[actions.left]\ntitle = 'Left Side'\n[actions.full]\ntitle = 'Full Screen'")
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        model.query = "move"
        model.selection = .card(try XCTUnwrap(model.visible.firstIndex { $0.id == "move" }))

        XCTAssertEqual(model.hint.text, "⏎ Place Window   ⌘, Settings   ⌘K Actions")
        XCTAssertTrue(model.handleKey(ActionKey(name: "k", isCommand: true)))
        XCTAssertEqual(try XCTUnwrap(model.menu).rows.map(\.title), ["Place Window", "Left Side", "Full Screen", "Hide from Search"])
        model.closeMenu()
        model.runSelected()

        try await wait("the first command") { host.confirms == ["Ran place"] }
        XCTAssertNil(model.openSheetID)
        XCTAssertEqual(host.dismissals, 1)
    }

    func testReturnOpensTheSheetOfASpotWhoseOnlyActionNeedsAFileAndTheMenuLeavesTheActionOut() async throws {
        try script("shelf", toml: "title = 'Shelf'\n[actions.keep]\ntitle = 'Keep'\ntakes = ['*']\ninputs.files = { type = '[file]', required = true }\n\(TestSpot.sheet)")
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        model.query = "shelf"
        model.selection = .card(try XCTUnwrap(model.visible.firstIndex { $0.id == "shelf" }))

        XCTAssertTrue(model.handleKey(ActionKey(name: "k", isCommand: true)))
        XCTAssertFalse(try XCTUnwrap(model.menu).rows.map(\.title).contains("Keep"))
        model.closeMenu()
        model.runSelected()

        try await wait("the sheet") { self.model.openSheetID == "shelf" && self.host.confirms == ["Ran show"] }
    }

    func testASpotWithNoSheetHasNoOpenInItsMenuBesideItsAction() async throws {
        try script("desk", toml: "title = 'Desk'\nsheet = false\n[actions.lay]\ntitle = 'Lay'\n[on]\n'openspot.app.launch' = true")
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        model.query = "desk"
        model.selection = .card(try XCTUnwrap(model.visible.firstIndex { $0.id == "desk" }))

        XCTAssertTrue(model.handleKey(ActionKey(name: "k", isCommand: true)))

        XCTAssertEqual(try XCTUnwrap(model.menu).rows.map(\.title), ["Lay", "Hide from Search"])
    }

    func testReturnOnASpotWithNoSheetAndNoActionOpensItsSettings() async throws {
        try script("shrink", toml: "title = 'Shrink'\nsheet = false")
        await model.reload()
        model.isShown = true
        model.panelWillShow()

        model.run(try entry("shrink"))

        XCTAssertTrue(model.isHubOpen)
        XCTAssertNil(model.openSheetID)
    }

    func testToDoListOpensTodaysListOnReturnAndOnItsShortcut() async throws {
        let log = folder.appendingPathComponent("calls")
        let toml = try String(contentsOf: Repo.spot("to-do-list").appendingPathComponent("spot.toml"), encoding: .utf8)
            .split(separator: "\n", omittingEmptySubsequences: false).filter { !$0.hasPrefix("main =") && !$0.hasPrefix("build =") && !$0.hasPrefix("test =") }.joined(separator: "\n")
        try "#!/bin/sh\nwhile read -r line; do printf '%s\\n' \"$line\" >> '\(log.path)'; done\n".writeScript(to: spots.spotFile("to-do-list"), toml: toml)
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        func opens() -> Int { ((try? String(contentsOf: log, encoding: .utf8)) ?? "").components(separatedBy: "\n").filter { $0 == "arg=open" }.count }

        model.run(try entry("to-do-list"))
        try await wait("the call of Return") { opens() == 1 }
        model.press(GlobalKey(spot: "to-do-list", act: .open, trigger: .key(try XCTUnwrap(Shortcut(text: "option+t")))))
        try await wait("the call of the shortcut") { opens() == 2 }

        XCTAssertNil(model.openSheetID)
        XCTAssertFalse(model.isHubOpen)
    }

    private func lines(of log: URL) -> [String] {
        ((try? String(contentsOf: log, encoding: .utf8)) ?? "").split(separator: "\n").map(String.init)
    }

    private func water(_ log: URL) throws {
        try """
        #!/bin/sh
        if [ "$1" = show ]; then
          printf 'item=a\\ntitle=Three glasses\\n'
        elif [ "$(\(TestSpot.input("dry-run")))" = true ]; then
          echo dry >> '\(log.path)'
        else
          echo "$1" >> '\(log.path)'
        fi
        """.writeScript(to: spots.spotFile("water"), toml: "title = 'Water'\n[actions.reset]\ntitle = 'Reset water'\ndry-run = true\n[actions.drink]\ntitle = 'Drink'\n\(TestSpot.sheet)")
    }

    func testReturnOnAnActionWithADryRunRunsItForReal() async throws {
        let log = folder.appendingPathComponent("log")
        try """
        #!/bin/sh
        if [ "$(\(TestSpot.input("dry-run")))" = true ]; then echo dry >> '\(log.path)'; else echo "$1" >> '\(log.path)'; fi
        """.writeScript(to: spots.spotFile("water"), toml: "title = 'Water'\n[actions.reset]\ntitle = 'Reset water'\ndry-run = true")
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        model.query = "water"
        model.selection = .card(try XCTUnwrap(model.visible.firstIndex { $0.id == "water" }))

        model.runSelected()

        try await wait("the action itself") { self.lines(of: log) == ["reset"] }
    }

    func testASearchRowOfAnActionWithADryRunRunsItForReal() async throws {
        let log = folder.appendingPathComponent("log")
        try water(log)
        await model.reload()
        let run = try XCTUnwrap(model.runsByID["water"])
        let reset = try XCTUnwrap(run.spot.commands.first { $0.id == "reset" }.map(CommandAction.command))

        _ = try await run.launch(reset, search: SearchQuery(text: ""))

        try await wait("the action itself") { self.lines(of: log) == ["reset"] }
    }

    func testReturnRunsTheOneCommandOfASpotWithRowsAndOpenInTheMenuShowsTheRows() async throws {
        try "#!/bin/sh\ncase \"$1\" in show) printf 'item=one\\ntitle=Hello there\\n\\nitem=two\\ntitle=Second\\n' ;; dictate) \(TestSpot.notify) 'Ran dictate' ;; esac\n"
            .writeScript(to: spots.spotFile("dictate"), toml: "title = 'Dictate'\n[actions.dictate]\ntitle = 'Dictate'\n\(TestSpot.sheet)\n\"openspot.app.update\" = true")
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        model.query = "dictate"
        model.selection = .card(try XCTUnwrap(model.visible.firstIndex { $0.id == "dictate" }))

        XCTAssertEqual(try entry("dictate").spot.mainCommand, "dictate")
        XCTAssertFalse(try entry("dictate").spot.opensOnReturn)
        XCTAssertEqual(model.hint.text, "⏎ Dictate   ⌘, Settings   ⌘K Actions")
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

        XCTAssertEqual(model.hint.text.components(separatedBy: "   ").first, "⏎ Download")
        model.runSelectedItem()

        XCTAssertEqual(host.dismissals, 0)
        model.moveItemLine(by: 1)
        XCTAssertEqual(model.hint.text.components(separatedBy: "   ").first, "⏎ Copy")
        model.runSelectedItem()
        try await wait("the close") { self.host.dismissals == 1 }
    }

    func testASheetWithATreeAndNoSearchFieldShowsOnlyItsOwnItemsOnOpen() async throws {
        try "#!/bin/sh\ncase \"$1\" in show) printf 'frame=\\nclass=gap-inner\\n\\nbox=list\\nrole=list\\n\\nitem=whisper\\nparent=list\\ntitle=Download\\npin=top\\n' ;; esac\n"
            .writeScript(to: spots.spotFile("dictate"), toml: "title = 'Dictate'\n[actions.dictate]\ntitle = 'Dictate'\n\(TestSpot.sheet)")
        await model.reload()
        model.isShown = true
        model.panelWillShow()

        model.run(.open, on: SpotsModel.Target(entry: try entry("dictate"), item: nil))

        try await wait("the rows") { model.openItems?.shown.count == 1 }
        XCTAssertEqual(model.openItems?.shown.map(\.run), ["whisper"])
        XCTAssertEqual(model.openItems?.search, .off)
        XCTAssertEqual(model.runsByID["dictate"]?.top.hasField, false)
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
        try "#!/bin/sh\ncase \"$1\" in show) printf 'field=k\\ntitle=Key\\ntype=shortcut\\n' ;; esac\n".writeScript(to: spots.spotFile("keys"), toml: "[actions.k]")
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

    private let wiping = "title = 'Wipe'\n[actions.wipe]\ntitle = 'Wipe'\nconfirm = 'Wiping everything'"

    private func waiting() throws -> Toast {
        try XCTUnwrap(model.toasts.queue.first { $0.note.fix == .wait && $0.note.words == "Wiping everything" })
    }

    func testACommandWithConfirmRunsWhenItsToastLeaves() async throws {
        try script("wipe", toml: wiping)
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        model.query = "wipe"
        model.selection = .card(try XCTUnwrap(model.visible.firstIndex { $0.id == "wipe" }))

        model.run(try entry("wipe"))

        let toast = try waiting()
        XCTAssertEqual(toast.mark, .countdown)
        XCTAssertEqual(toast.lasts, 5)
        XCTAssertEqual(host.dismissals, 1)
        XCTAssertEqual(model.hint.text, "⏎ Wipe   ⌘, Settings   ⌘K Actions")
        XCTAssertEqual(model.runsByID["wipe"]?.calls.isEmpty, true)
        model.toasts.dismiss(toast.id)
        try await wait("the command") { host.confirms.contains("Ran wipe") }
    }

    func testAnUndoOfACommandWithConfirmNeverRunsIt() async throws {
        try script("wipe", toml: wiping)
        try script("other", toml: "title = 'Other'\n[actions.other]\ntitle = 'Other'")
        await model.reload()
        model.isShown = true

        model.run(try entry("wipe"))
        model.toasts.press(try waiting().id)
        model.run(try entry("other"))

        try await wait("the other command") { host.confirms.contains("Ran other") }
        XCTAssertFalse(host.confirms.contains("Ran wipe"))
        XCTAssertFalse(model.toasts.queue.contains { $0.note.fix == .wait })
    }

    func testAGlobalKeyOrAnOpenKeyOfACommandWithConfirmRunsWhenItsToastLeavesWithNoPanel() async throws {
        try script("wipe", toml: wiping)
        _ = try model.files.config.change { $0.assign(.tap(.option), to: "wipe", act: .command("wipe")) }
        await model.reload()
        let key = try XCTUnwrap(model.assignedKeys.all.first { $0.spot == "wipe" })

        let open = GlobalKey(spot: "wipe", act: .open, trigger: .key(try XCTUnwrap(Shortcut(text: "ctrl+option+w"))))

        for (count, pressed) in [key, open].enumerated() {
            model.press(pressed)

            XCTAssertEqual(host.shows, 0, "\(pressed.act)")
            model.toasts.dismiss(try waiting().id)
            try await wait("the command of \(pressed.act)") { self.host.confirms.filter { $0 == "Ran wipe" }.count == count + 1 }
        }
    }

    func testAMenuRowWithConfirmClosesTheMenuAndRunsWhenItsToastLeaves() async throws {
        try script("wipe", toml: "\(wiping)\n[actions.keep]\ntitle = 'Keep'\n\(TestSpot.sheet)")
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        model.query = "wipe"
        model.selection = .card(try XCTUnwrap(model.visible.firstIndex { $0.id == "wipe" }))
        XCTAssertTrue(model.handleKey(ActionKey(name: "k", isCommand: true)))

        model.pressMenu(row: try XCTUnwrap(model.menu?.shown.firstIndex { $0.title == "Wipe" }))

        XCTAssertNil(model.menu)
        let toast = try waiting()
        XCTAssertFalse(host.confirms.contains("Ran wipe"))
        model.toasts.dismiss(toast.id)
        try await wait("the command") { host.confirms.contains("Ran wipe") }
    }
}
