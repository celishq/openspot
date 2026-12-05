import XCTest
@testable import OpenspotCore

@MainActor
final class SpotFloatTests: XCTestCase {
    private var folder: URL!
    private var defaults: UserDefaults!
    private var suite = ""
    private var host: FakeHost!
    private var model: SpotsModel!

    override func setUp() async throws {
        folder = FileManager.default.temporaryDirectory.appendingPathComponent("openspot-float-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: spots, withIntermediateDirectories: true)
        suite = "openspot-float-\(UUID().uuidString)"
        defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        host = FakeHost()
        let files = AppPlaces(
            environment: ["OPENSPOT_SPOTS": spots.path, "OPENSPOT_CONFIG": folder.appendingPathComponent("config").path],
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

    private func script(_ name: String, toml: String, _ body: String) throws {
        try TestSpot(toml: toml.contains("places") ? toml : "places = ['panel', 'window']\n" + toml, body: "\(body)").write(to: spots.spotFile(name))
    }

    private func key(_ spot: String) throws -> GlobalKey {
        GlobalKey(spot: spot, act: .float, trigger: .key(try XCTUnwrap(Shortcut(text: "ctrl+option+s"))))
    }

    private func floatList() async throws {
        try script("list", toml: "[actions.rename]\ninputs.name = { type = 'text', required = true }", """
        \(TestSpot.event)
        item=$(printf '%s\\n' "$in" | sed -n 's/^input\\.openspot\\.item=//p')
        case "$1" in
          show) printf 'item=a\\ntitle=%s\\n\\nitem=b\\ntitle=Banana\\n\\nbutton=trash\\ntitle=Trash\\nshortcut=cmd+backspace\\n\\nbutton=rename\\ntitle=Rename\\n' "$ev" ;;
          press) \(TestSpot.notify) "Opened $item" ;;
          trash) \(TestSpot.notify) "Trashed $item" ;;
        esac
        """)
        await model.reload()
        model.press(try key("list"))
        try await wait("the floating list") { model.sheets["list"]?.list.shown.count == 2 }
    }

    func testAKeyWithNoCommandFloatsItsSheetAndLeavesThePanel() async throws {
        try await floatList()

        XCTAssertEqual(host.floats, ["list"])
        XCTAssertEqual(host.shows, 0)
        XCTAssertNil(model.openSheetID)
        XCTAssertEqual(model.runs.floating, ["list"])
        XCTAssertEqual(model.sheets["list"]?.list.shown.first?.title, "openspot.sheet.open")
    }

    func testAFloatThatOpensDuringADragFollowsItAndOneWithNoDragDoesNot() async throws {
        try script("list", toml: "", "printf 'item=a\\ntitle=A\\n'")
        await model.reload()

        host.isMouseDown = true
        model.press(try key("list"))
        try await wait("the float during the drag") { host.floats == ["list"] }
        host.isMouseDown = false
        model.press(try key("list"))
        model.press(try key("list"))

        try await wait("the float with no drag") { host.floats == ["list", "list"] }
        XCTAssertEqual(host.floatsFollowingDrag, [true, false])
    }

    func testTheSameKeyAgainClosesTheFloatAndDuringADragBringsItToThePointer() async throws {
        try await floatList()

        host.isMouseDown = true
        model.press(try key("list"))

        XCTAssertEqual(host.floats, ["list", "list"])
        XCTAssertEqual(model.runs.floating, ["list"])

        host.isMouseDown = false
        model.press(try key("list"))

        XCTAssertEqual(host.landings, ["list"])
        XCTAssertEqual(model.runs.floating, [])
    }

    func testAButtonOfAFloatWithADryRunShowsWhatItWouldDoInTheFloatAndReturnRunsIt() async throws {
        try script("water", toml: "[actions.wipe]\ntitle = 'Wipe'\ndry-run = true\n[on]\n\"openspot.sheet.open\" = true", """
        \(TestSpot.event)
        if [ "$1" = show ]; then
          printf 'item=a\\ntitle=Three glasses\\n\\nbutton=wipe\\ntitle=Wipe\\n'
        elif printf '%s\\n' "$in" | grep -q '^input\\.openspot\\.dry-run=true$'; then
          printf 'item=plan\\ntitle=Removes 3 glasses\\n'
        else
          \(TestSpot.notify) "Ran $1"
        fi
        """)
        await model.reload()
        model.press(try key("water"))
        try await wait("the floating sheet") { model.sheets["water"]?.list.shown.map(\.title) == ["Three glasses"] }
        let sheet = try XCTUnwrap(model.sheets["water"])
        let item = try XCTUnwrap(sheet.list.shown.first)
        let entry = try XCTUnwrap(model.entry("water"))

        model.run(try XCTUnwrap(sheet.spot.frameActions(for: item).first { $0.id == "wipe" }), on: SpotsModel.Target(entry: entry, item: item), in: .float)

        try await wait("the dry-run in the float") { sheet.list.shown.map(\.title) == ["Removes 3 glasses"] }
        XCTAssertEqual(sheet.dryRun?.title, "Wipe")
        XCTAssertEqual(host.confirms, [])
        XCTAssertTrue(model.handleFloatKey(ActionKey(name: "return"), in: "water"))
        try await wait("the action itself") { host.confirms == ["Ran wipe"] }
    }

    func testTheKeysOfAFloatMoveThePickAndCloseIt() async throws {
        try await floatList()

        XCTAssertTrue(model.handleFloatKey(ActionKey(name: "down"), in: "list"))
        XCTAssertTrue(model.handleFloatKey(ActionKey(name: "return"), in: "list"))

        try await wait("the pick") { host.confirms == ["Opened b"] }
        XCTAssertEqual(model.runs.floating, ["list"])
        XCTAssertEqual(model.sheets["list"]?.list.selectedItem?.run, "b")

        XCTAssertTrue(model.handleFloatKey(ActionKey(name: "escape"), in: "list"))

        XCTAssertEqual(host.landings, ["list"])
        XCTAssertEqual(model.runs.floating, [])
        XCTAssertFalse(model.handleFloatKey(ActionKey(name: "k"), in: "list"))
    }

    func testCommandAndAnArrowJumpToTheFirstOrTheLastRowOfAFloat() async throws {
        try await floatList()
        let last = try XCTUnwrap(model.sheets["list"]?.list.shown.last?.run)

        XCTAssertTrue(model.handleFloatKey(ActionKey(name: "down", isCommand: true), in: "list"))
        XCTAssertEqual(model.sheets["list"]?.list.selectedItem?.run, last)
        XCTAssertTrue(model.handleFloatKey(ActionKey(name: "up", isCommand: true), in: "list"))
        XCTAssertEqual(model.sheets["list"]?.list.selectedItem?.run, "a")
    }

    func testTheRowUnderThePointerOfAFloatIsTheSelectedRow() async throws {
        try await floatList()
        let row = try XCTUnwrap(model.sheets["list"]?.list.shown.first { $0.run == "b" })

        model.point(at: .floatItem("list", row))

        XCTAssertEqual(model.sheets["list"]?.list.selectedItem?.run, "b")
    }

    func testTheShortcutOfAnActionRunsOnTheSelectedRowOfAFloat() async throws {
        try await floatList()

        XCTAssertTrue(model.handleFloatKey(ActionKey(name: "backspace", isCommand: true), in: "list"))

        try await wait("the action") { host.confirms == ["Trashed a"] }
        XCTAssertEqual(host.dismissals, 0)
    }

    func testAnActionThatAsksWithAFormOpensTheSpotInThePanelWithTheForm() async throws {
        try await floatList()
        let rename = try XCTUnwrap(model.sheets["list"]?.spot.frameActions.first { $0.id == "rename" })
        let entry = try XCTUnwrap(model.cards.first { $0.id == "list" })

        model.run(rename, on: SpotsModel.Target(entry: entry, item: model.sheets["list"]?.list.selectedItem), in: .float)

        XCTAssertEqual(host.shows, 1)
        try await wait("the form in the panel") { model.openSheetID == "list" && model.form?.action.id == "rename" }
    }

    func testAPickInAFloatThatAnswersWithAFormOpensTheSpotInThePanelWithTheForm() async throws {
        try script("list", toml: "", """
        case "$1" in
          press) printf 'form=\\ntitle=Minutes\\n\\nfield=minutes\\ntitle=Minutes\\n' ;;
          *) printf 'item=custom\\ntitle=Custom…\\n' ;;
        esac
        """)
        await model.reload()
        model.press(try key("list"))
        try await wait("the floating list") { model.sheets["list"]?.list.shown.count == 1 }

        XCTAssertTrue(model.handleFloatKey(ActionKey(name: "return"), in: "list"))

        try await wait("the form in the panel") { model.form?.draft.form.title == "Minutes" && model.openSheetID == "list" }
        XCTAssertEqual(host.shows, 1)
    }

    func testReturnOnTheNewRowOfAFloatOpensTheSpotInThePanelWithItsForm() async throws {
        try script("list", toml: "[actions.new]\ninputs.url = 'text'", """
        case "$1" in
          new) printf 'form=\\ntitle=New link\\n\\nfield=url\\ntitle=Link\\n' ;;
          *) printf 'button=new\\ntitle=New link\\nscope=spot\\nshortcut=cmd+n\\nclose=false\\n\\nitem=a\\ntitle=Apple\\n' ;;
        esac
        """)
        await model.reload()
        model.press(try key("list"))
        try await wait("the floating list") { model.sheets["list"]?.list.shown.count == 2 }

        XCTAssertTrue(model.handleFloatKey(ActionKey(name: "return"), in: "list"))

        try await wait("the form in the panel") { model.form?.draft.form.title == "New link" && model.openSheetID == "list" }
        XCTAssertEqual(host.shows, 1)
    }

    func testAFloatOfPartsKeepsItsValuesWhenThePanelClosesAndDropsThemWhenItCloses() async throws {
        try script("note", toml: "", "printf 'frame=\\nclass=gap-inner\\n\\nfield=note\\nvalue=hi\\n'")
        await model.reload()
        model.press(try key("note"))
        try await wait("the parts") { model.sheets["note"]?.panel != nil }

        model.panelWillShow()
        model.runs.panelOpened()
        host.dismiss()

        XCTAssertNotNil(model.sheets["note"]?.panel)

        model.land("note")

        XCTAssertNil(model.sheets["note"]?.panel)
        XCTAssertEqual(host.landings, ["note"])
    }

    func testAFloatOfPartsWithNoFieldKeepsItsPartsWhenItCloses() async throws {
        try script("note", toml: "", "printf 'frame=\\nclass=gap-inner\\n\\ntext=hi\\ntitle=Hi\\n'")
        await model.reload()
        model.press(try key("note"))
        try await wait("the parts") { model.sheets["note"]?.panel != nil }

        model.land("note")

        XCTAssertNotNil(model.sheets["note"]?.panel)
        XCTAssertEqual(host.landings, ["note"])
    }

    func testADropOnAFloatGoesToItsScriptAndLeavesThePanel() async throws {
        try script("shelf", toml: "[actions.drop]\ntakes = ['*']\ninputs.file = { type = '[file]', required = true }", """
        case "$1" in
          show) printf 'item=a\\n' ;;
          drop) \(TestSpot.notify) "Kept $(sed -n 's/^input\\.file=//p' | tr '\\n' ' ' | sed 's/ $//')" ;;
        esac
        """)
        await model.reload()
        model.press(try key("shelf"))
        try await wait("the float") { model.sheets["shelf"]?.list.shown.count == 1 }

        let files = ["a.png", "b.txt", "c.spot"].map { folder.appendingPathComponent($0).path }
        try files.forEach { try Data().write(to: URL(fileURLWithPath: $0)) }

        host.draggedPaths = [files[2]]
        model.followDrag()
        XCTAssertFalse(model.acceptsDrop([files[2]], on: "shelf", in: .float))
        host.draggedPaths = Array(files.prefix(2))
        model.followDrag()
        XCTAssertFalse(model.acceptsDrop(Array(files.prefix(2)), on: "shelf", in: .float))
        try await wait("the kinds of the dragged files") { self.model.acceptsDrop(Array(files.prefix(2)), on: "shelf", in: .float) }
        XCTAssertEqual(model.dropWords(Array(files.prefix(2)), on: "shelf"), "Add 2 files")
        XCTAssertTrue(model.drop(Array(files.prefix(2)), on: "shelf", in: .float))

        try await wait("the drop") { host.confirms == ["Kept \(files[0]) \(files[1])"] }
        XCTAssertEqual(host.shows, 0)
        XCTAssertNil(model.openSheetID)
    }

    func testAShakeWhileARowThatTakesOneRecordsGivesItTheShake() async throws {
        let given = folder.appendingPathComponent("given").path
        try script("keys", toml: "title = 'Keys'", """
        case "$1" in
          show) printf 'button=press\\ntitle=Change\\nclose=false\\n\\nfield=panel-key\\ntype=shortcut\\ntitle=Open\\nvalue=ctrl+space\\n\\nfield=float:shelf\\ntype=shortcut\\ntitle=Float\\nshake=true\\n' ;;
          *) printf '%s %s' "$1" "$(sed -n 's/^input\\.openspot\\.value=//p')" > '\(given)' ;;
        esac
        """)
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("config"), withIntermediateDirectories: true)
        try "[[spots]]\nid = \"keys\"\nkey = \"cmd+,\"\n".write(to: folder.appendingPathComponent("config/config.toml"), atomically: true, encoding: .utf8)
        await model.reload()
        model.isShown = true
        model.panelWillShow()
        XCTAssertTrue(model.handleKey(ActionKey(name: ",", isCommand: true)))
        try await wait("the rows of the keys") { model.openItems?.shown.contains { $0.run == "float:shelf" } == true }

        model.toggleRecording(id: "panel-key")
        XCTAssertEqual(model.recordingWords, "Press keys")
        model.recordShake()
        XCTAssertEqual(model.recording, "panel-key")

        model.toggleRecording(id: "float:shelf")
        XCTAssertEqual(model.recordingWords, "Press keys or shake")
        model.recordShake()

        XCTAssertNil(model.recording)
        try await wait("the shake given to the row") { (try? String(contentsOfFile: given, encoding: .utf8)) == "float:shelf shake" }
    }

    func testAFloatOfASpotWithNoEventAsksItWhatToShow() async throws {
        try script("go", toml: "title = 'Go'", "printf 'item=a\\ntitle=Went\\n'")
        await model.reload()

        model.press(try key("go"))

        XCTAssertEqual(host.floats, ["go"])
        try await wait("the read") { self.model.sheets["go"]?.list.shown.map(\.title) == ["Went"] }
        XCTAssertEqual(host.dismissals, 0)
    }

    private func windowSpot() async throws {
        try script("store", toml: "places = ['panel', 'window']\n[actions.rename]\ninputs.name = { type = 'text', required = true }", "printf 'item=a\\ntitle=Apple\\n'")
        _ = try model.files.config.change { $0.arrangement.set(isWindow: true, of: "store") }
        await model.reload()
    }

    func testAPressOfASpotThatOffersAWindowOpensItsWindowAndNotThePanel() async throws {
        try await windowSpot()

        model.press("store")
        try await wait("the window") { host.windows == ["store"] }

        XCTAssertEqual(host.shows, 0)
        XCTAssertNil(model.openSheetID)
        XCTAssertEqual(model.runs.floating, ["store"])
        try await wait("its rows") { model.sheets["store"]?.list.shown.first?.title == "Apple" }
    }

    func testOpenOfASpotThatOffersAWindowOpensItsWindowAndHidesThePanel() async throws {
        try await windowSpot()
        model.isShown = true

        XCTAssertTrue(model.open("store"))
        try await wait("the window") { host.windows == ["store"] }

        XCTAssertEqual(host.dismissals, 0)
        XCTAssertFalse(model.isShown)
        XCTAssertNil(model.openSheetID)
    }

    func testAFormOfAWindowSpotSaysItDoesNotShowYetAndOpensNoPanel() async throws {
        try await windowSpot()
        model.press("store")
        try await wait("the window") { host.windows == ["store"] }
        let entry = try XCTUnwrap(model.cards.first { $0.id == "store" })
        let rename = CommandAction(id: "rename", title: "Rename")

        model.run(rename, on: SpotsModel.Target(entry: entry, item: model.sheets["store"]?.list.shown.first), in: .window)

        XCTAssertEqual(host.notes, ["Rename asks with a form or a second press, which a window does not show yet."])
        XCTAssertEqual(host.shows, 0)
    }

    func testAPickInAWindowThatAnswersWithAFormSaysItDoesNotShowYetAndOpensNoPanel() async throws {
        try script("store", toml: "places = ['panel', 'window']", """
        case "$1" in
          press) printf 'form=\\ntitle=Minutes\\n\\nfield=minutes\\ntitle=Minutes\\n' ;;
          *) printf 'item=custom\\ntitle=Custom…\\n' ;;
        esac
        """)
        _ = try model.files.config.change { $0.arrangement.set(isWindow: true, of: "store") }
        await model.reload()
        model.press("store")
        try await wait("the window") { host.windows == ["store"] && model.sheets["store"]?.list.shown.count == 1 }
        let entry = try XCTUnwrap(model.cards.first { $0.id == "store" })

        model.pick(try XCTUnwrap(model.sheets["store"]?.list.shown.first), of: entry, in: .window)

        try await wait("the note") { host.notes == ["Custom… asks with a form, which a window does not show yet."] }
        XCTAssertEqual(host.shows, 0)
    }

    func testAWindowReadsAgainWhenTheSpotsChange() async throws {
        let log = folder.appendingPathComponent("reads")
        try script("store", toml: "places = ['panel', 'window']", "echo read >> '\(log.path)'\nprintf 'item=a\\ntitle=Apple\\n'")
        _ = try model.files.config.change { $0.arrangement.set(isWindow: true, of: "store") }
        await model.reload()
        model.press("store")
        let reads = { ((try? String(contentsOf: log, encoding: .utf8)) ?? "").split(separator: "\n").count }
        try await wait("the first read") { reads() == 1 }

        try script("other", toml: "title = 'Other'", "true")
        await model.reload()

        try await wait("a read after the load") { reads() == 2 }
    }

    func testAWindowThatClosesLandsItsSpotAndAnotherPressOpensItAgain() async throws {
        try await windowSpot()
        model.press("store")
        try await wait("the window") { host.windows == ["store"] }

        model.land("store")
        XCTAssertEqual(model.runs.floating, [])

        model.press("store")
        try await wait("the window again") { host.windows == ["store", "store"] }
    }
}
