import XCTest
@testable import OpenspotCore

@MainActor
final class SpotFloatTests: PanelCase {
    private var clock = FakeClock()

    override var runClock: RunClock {
        clock.value
    }

    override func setUp() async throws {
        try await super.setUp()
        takeCalls()
    }

    override func script(_ name: String, toml: String, _ body: String) throws {
        try TestSpot(toml: toml.contains("places") ? toml : "places = ['card']\n" + toml, body: "\(body)").write(to: spots.spotFile(name))
    }

    private func key(_ spot: String) throws -> GlobalKey {
        GlobalKey(spot: spot, act: .float, trigger: .key(try XCTUnwrap(Shortcut(text: "ctrl+option+s"))))
    }

    private func floatList() async throws {
        try script("list", toml: "[actions.rename]\ninputs.name = 'text'", """
        \(TestSpot.event)
        item=$(printf '%s\\n' "$in" | \(TestSpot.input("item")))
        case "$1" in
          show) printf 'item=a\\ntitle=%s\\n\\nitem=b\\ntitle=Banana\\n\\nbutton=trash\\ntitle=Trash\\nshortcut=cmd+backspace\\n\\nbutton=rename\\ntitle=Rename\\n' "$ev" ;;
          press) \(TestSpot.notify) "Opened $item" ;;
          trash) \(TestSpot.notify) "Trashed $item" ;;
          rename) printf 'form=rename\\ntitle=Rename\\n\\nfield=name\\ntitle=Name\\n' ;;
        esac
        """)
        await model.reload()
        model.press(try key("list"))
        try await wait("the floating list") { model.runsByID["list"]?.list.shown.count == 2 }
    }

    private func press(_ name: String, command: Bool = false) -> Bool {
        model.handleFloatKey(ActionKey(name: name, isCommand: command), in: "list")
    }

    func testTheMenuOfAFloatActsOnItsRowAndLeavesThePanelAlone() async throws {
        try await floatList()
        XCTAssertTrue(press("down"))

        XCTAssertTrue(press("k", command: true))

        XCTAssertEqual(model.menuHome, .float("list"))
        XCTAssertEqual(model.menuTarget?.item?.title, "Banana")
        XCTAssertFalse(model.isMenuOpen)
        XCTAssertTrue(model.menu?.rows.contains { $0.title == "Trash" } == true)
        model.searchMenu("trash")
        XCTAssertTrue(press("return"))
        XCTAssertNil(model.menu)
        try await wait("the trash") { self.host.confirms == ["Trashed b"] }
    }

    func testEscClosesTheMenuOfAFloatBeforeTheFloatAndLandingClosesBoth() async throws {
        try await floatList()
        XCTAssertTrue(press("k", command: true))

        XCTAssertTrue(press("escape"))

        XCTAssertNil(model.menu)
        XCTAssertTrue(model.runs.floating.contains("list"))
        XCTAssertTrue(press("k", command: true))
        model.land("list")
        XCTAssertNil(model.menu)
    }

    func testARightClickInAFloatOpensTheMenuOfTheRowUnderThePointer() async throws {
        try await floatList()
        let banana = try XCTUnwrap(model.runsByID["list"]?.list.shown.last)
        model.point(at: .item(banana, of: "list", moved: false))

        XCTAssertTrue(model.opensMenu(inFloat: "list"))

        XCTAssertEqual(model.menuTarget?.item?.title, "Banana")
    }

    private func floatPicker() async throws {
        try script("picker", toml: "", """
        \(TestSpot.event)
        item=$(printf '%s\\n' "$in" | \(TestSpot.input("item")))
        case "$1" in
          show) printf 'item=a\\ntitle=A\\n\\nitem=b\\ntitle=B\\n\\nitem=c\\ntitle=C\\n\\nbutton=paste\\ntitle=Paste\\nshortcut=cmd+return\\nscope=item\\n' ;;
          paste) \(TestSpot.notify) "Pasted $item" ;;
          press) \(TestSpot.notify) "Copied $item" ;;
        esac
        """)
        await model.reload()
    }

    func testAHeldKeyMovesThePickWithEachTapAndPastesItAtTheRelease() async throws {
        try await floatPicker()

        model.press(try key("picker"), isHeld: true)
        try await wait("the floating picker") { model.runsByID["picker"]?.list.shown.count == 3 }
        model.press(try key("picker"), isHeld: true)
        model.press(try key("picker"), isHeld: true)
        model.releaseFloatKey()

        try await wait("the paste") { host.confirms == ["Pasted c"] }
        XCTAssertEqual(host.landings, ["picker"])
    }

    func testAKeyThatStaysDownMovesThePickByItselfAndLoopsUntilItIsLetGo() async throws {
        try await floatPicker()
        let picked = { self.model.runsByID["picker"]?.list.selectedItem?.title }

        model.press(try key("picker"), isHeld: true)
        try await wait("the floating picker") { model.runsByID["picker"]?.list.shown.count == 3 }
        for (pause, title) in [(FloatHold.cycleDelay, "B"), (FloatHold.cyclePause, "C"), (FloatHold.cyclePause, "A"), (FloatHold.cyclePause, "B")] {
            try await wait("the pause before \(title)") { clock.isSleeping(for: pause) }
            clock.advance(by: pause)
            try await wait("the pick of \(title)") { picked() == title }
        }
        try await wait("the next pause") { clock.isSleeping(for: FloatHold.cyclePause) }
        model.liftFloatKey()
        try await wait("the end of the cycle") { !clock.isSleeping(for: FloatHold.cyclePause) }
        XCTAssertEqual(picked(), "B")
        XCTAssertEqual(host.confirms, [])

        model.press(try key("picker"), isHeld: true)
        XCTAssertEqual(picked(), "C")
        model.releaseFloatKey()
        try await wait("the paste") { host.confirms == ["Pasted c"] }
        try await wait("no cycle after the release") { !clock.isSleeping(for: FloatHold.cycleDelay) }
    }

    func testAHeldKeyStopsOnEachRowAndLoopsFromTheLastBackToTheFirst() async throws {
        try script("picker", toml: "", """
        \(TestSpot.event)
        item=$(printf '%s\\n' "$in" | \(TestSpot.input("item")))
        case "$1" in
          show) printf 'item=a\\ntitle=A\\n\\nitem=b\\ntitle=B\\n\\nitem=more\\ntitle=More\\nhides=press\\nhides=paste\\n\\nbutton=paste\\ntitle=Paste\\nshortcut=cmd+return\\nscope=item\\n' ;;
          paste) \(TestSpot.notify) "Pasted $item" ;;
          press) \(TestSpot.notify) "Copied $item" ;;
        esac
        """)
        await model.reload()

        model.press(try key("picker"), isHeld: true)
        try await wait("the floating picker") { model.runsByID["picker"]?.list.shown.count == 3 }
        model.press(try key("picker"), isHeld: true)
        model.press(try key("picker"), isHeld: true)
        XCTAssertEqual(model.runsByID["picker"]?.list.selectedItem?.title, "More")
        model.press(try key("picker"), isHeld: true)
        model.releaseFloatKey()

        try await wait("the paste") { host.confirms == ["Pasted a"] }
    }

    func testAnArrowPastTheEndOfAFloatGoesRoundAndAHeldArrowStops() async throws {
        try await floatPicker()
        model.press(try key("picker"))
        try await wait("the floating picker") { model.runsByID["picker"]?.list.shown.count == 3 }
        let list = { self.model.runsByID["picker"]?.list.selectedItem?.title }

        XCTAssertTrue(model.handleFloatKey(ActionKey(name: "up"), in: "picker"))
        XCTAssertEqual(list(), "C")
        XCTAssertTrue(model.handleFloatKey(ActionKey(name: "down", isRepeat: true), in: "picker"))
        XCTAssertEqual(list(), "C")
        XCTAssertTrue(model.handleFloatKey(ActionKey(name: "down"), in: "picker"))
        XCTAssertEqual(list(), "A")
    }

    func testAHeldKeyWithNoTapPastesTheFirstPickAfterAWhileAndAQuickPressStaysOpen() async throws {
        try await floatPicker()

        model.press(try key("picker"), isHeld: true)
        try await wait("the floating picker") { model.runsByID["picker"]?.list.shown.count == 3 }
        model.releaseFloatKey()
        XCTAssertEqual(model.runs.floating, ["picker"])
        XCTAssertTrue(model.handleFloatKey(ActionKey(name: "escape"), in: "picker"))

        model.press(try key("picker"), isHeld: true)
        try await wait("the floating picker again") { model.runs.floating == ["picker"] && model.runsByID["picker"]?.list.shown.count == 3 }
        clock.advance(by: 0.5)
        model.releaseFloatKey()

        try await wait("the paste") { host.confirms == ["Pasted a"] }
    }

    func testAFloatWithNothingToPickStaysOpenWhenItsKeyIsLetGoAfterAWhile() async throws {
        try script("note", toml: "", "printf 'frame=\\nclass=gap-inner\\n\\nfield=note\\nvariant=multiline\\nvalue=hi\\n'")
        await model.reload()

        model.press(try key("note"), isHeld: true)
        try await wait("the parts") { model.runsByID["note"]?.panel != nil }
        clock.advance(by: 2 * FloatHold.tapLimit)
        model.releaseFloatKey()

        XCTAssertEqual(model.runs.floating, ["note"])
        XCTAssertFalse(model.isHoldingFloatKey)
    }

    func testAPressThatNoKeyHoldsStartsNoHold() async throws {
        try await floatPicker()

        model.press(try key("picker"))
        try await wait("the floating picker") { model.runsByID["picker"]?.list.shown.count == 3 }
        clock.advance(by: 0.5)
        model.releaseFloatKey()

        XCTAssertEqual(model.runs.floating, ["picker"])
        XCTAssertEqual(host.confirms, [])
    }

    func testAKeyWithNoCommandFloatsItsSheetAndLeavesThePanel() async throws {
        try await floatList()

        XCTAssertEqual(host.floats, ["list"])
        XCTAssertEqual(host.shows, 0)
        XCTAssertNil(model.openSheetID)
        XCTAssertEqual(model.runs.floating, ["list"])
        XCTAssertEqual(model.runsByID["list"]?.list.shown.first?.title, "openspot.sheet.open")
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

    func testTheKeysOfAFloatMoveThePickAndCloseIt() async throws {
        try await floatList()

        XCTAssertTrue(model.handleFloatKey(ActionKey(name: "down"), in: "list"))
        XCTAssertTrue(model.handleFloatKey(ActionKey(name: "return"), in: "list"))

        try await wait("the pick") { host.confirms == ["Opened b"] }
        XCTAssertEqual(model.runs.floating, ["list"])
        XCTAssertEqual(model.runsByID["list"]?.list.selectedItem?.run, "b")

        XCTAssertTrue(model.handleFloatKey(ActionKey(name: "escape"), in: "list"))

        XCTAssertEqual(host.landings, ["list"])
        XCTAssertEqual(model.runs.floating, [])
        XCTAssertFalse(model.handleFloatKey(ActionKey(name: "k"), in: "list"))
    }

    func testCommandAndAnArrowJumpToTheFirstOrTheLastRowOfAFloat() async throws {
        try await floatList()
        let last = try XCTUnwrap(model.runsByID["list"]?.list.shown.last?.run)

        XCTAssertTrue(model.handleFloatKey(ActionKey(name: "down", isCommand: true), in: "list"))
        XCTAssertEqual(model.runsByID["list"]?.list.selectedItem?.run, last)
        XCTAssertTrue(model.handleFloatKey(ActionKey(name: "up", isCommand: true), in: "list"))
        XCTAssertEqual(model.runsByID["list"]?.list.selectedItem?.run, "a")
    }

    func testTheRowUnderThePointerOfAFloatIsTheSelectedRow() async throws {
        try await floatList()
        let row = try XCTUnwrap(model.runsByID["list"]?.list.shown.first { $0.run == "b" })

        model.point(at: .item(row, of: "list", moved: true))

        XCTAssertEqual(model.runsByID["list"]?.list.selectedItem?.run, "b")
    }

    func testTheShortcutOfAnActionRunsOnTheSelectedRowOfAFloat() async throws {
        try await floatList()

        XCTAssertTrue(model.handleFloatKey(ActionKey(name: "backspace", isCommand: true), in: "list"))

        try await wait("the action") { host.confirms == ["Trashed a"] }
        XCTAssertEqual(host.dismissals, 0)
    }

    func testAnActionThatAsksWithAFormOpensTheSpotInThePanelWithTheForm() async throws {
        try await floatList()
        let rename = try XCTUnwrap(model.runsByID["list"]?.spot.frameActions.first { $0.id == "rename" })
        let entry = try XCTUnwrap(model.cards.first { $0.id == "list" })

        model.run(rename, on: SpotsModel.Target(entry: entry, item: model.runsByID["list"]?.list.selectedItem, in: .float))

        try await wait("the form in the panel") { model.openSheetID == "list" && model.form?.action.id == "rename" }
        XCTAssertEqual(host.shows, 1)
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
        try await wait("the floating list") { model.runsByID["list"]?.list.shown.count == 1 }

        XCTAssertTrue(model.handleFloatKey(ActionKey(name: "return"), in: "list"))

        try await wait("the form in the panel") { model.form?.draft.form.title == "Minutes" && model.openSheetID == "list" }
        XCTAssertEqual(host.shows, 1)
    }

    func testReturnOnTheNewRowOfAFloatOpensTheSpotInThePanelWithItsForm() async throws {
        try script("list", toml: "[actions.new]\ninputs.url = 'text'", """
        case "$1" in
          new) printf 'form=\\ntitle=New link\\n\\nfield=url\\ntitle=Link\\n' ;;
          *) printf 'button=new\\ntitle=New link\\nscope=spot\\nshortcut=cmd+n\\nclose=false\\n\\nbox=list\\nrole=list\\nnew=new\\n\\nitem=a\\nparent=list\\ntitle=Apple\\n' ;;
        esac
        """)
        await model.reload()
        model.press(try key("list"))
        try await wait("the floating list") { model.runsByID["list"]?.list.shown.count == 2 }

        XCTAssertTrue(model.handleFloatKey(ActionKey(name: "return"), in: "list"))

        try await wait("the form in the panel") { model.form?.draft.form.title == "New link" && model.openSheetID == "list" }
        XCTAssertEqual(host.shows, 1)
    }

    func testAFloatOfPartsKeepsItsValuesWhenThePanelClosesAndDropsThemWhenItCloses() async throws {
        try script("note", toml: "", "printf 'frame=\\nclass=gap-inner\\n\\nfield=note\\nvalue=hi\\n'")
        await model.reload()
        model.press(try key("note"))
        try await wait("the parts") { model.runsByID["note"]?.panel != nil }

        model.panelWillShow()
        model.runs.panelOpened()
        host.dismiss()

        XCTAssertNotNil(model.runsByID["note"]?.panel)

        model.land("note")

        XCTAssertNil(model.runsByID["note"]?.panel)
        XCTAssertEqual(host.landings, ["note"])
    }

    func testAFloatOfPartsWithNoFieldKeepsItsPartsWhenItCloses() async throws {
        try script("note", toml: "", "printf 'frame=\\nclass=gap-inner\\n\\ntext=hi\\nvalue=Hi\\n'")
        await model.reload()
        model.press(try key("note"))
        try await wait("the parts") { model.runsByID["note"]?.panel != nil }

        model.land("note")

        XCTAssertNotNil(model.runsByID["note"]?.panel)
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
        try await wait("the float") { model.runsByID["shelf"]?.list.shown.count == 1 }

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
          *) printf '%s %s' "$1" "$(\(TestSpot.input("value")))" > '\(given)' ;;
        esac
        """)
        try FileManager.default.createDirectory(at: folder.appendingPathComponent("config"), withIntermediateDirectories: true)
        try "[[spots]]\nid = \"keys\"\nkey = \"cmd+,\"\n".write(to: folder.appendingPathComponent("config/config.toml"), atomically: true, encoding: .utf8)
        await openPanel()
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
        try await wait("the read") { self.model.runsByID["go"]?.list.shown.map(\.title) == ["Went"] }
        XCTAssertEqual(host.dismissals, 0)
    }

    private func floatFrame(_ blocks: String) async throws -> String {
        let calls = folder.appendingPathComponent("calls").path
        try script("tool", toml: "title = 'Tool'\n\(TestSpot.sheet)\n[actions.go]", "case \"$1\" in show) printf 'frame=\\nclass=gap-inner\\n\\n\(blocks)' ;; *) echo \"$1\" >> '\(calls)' ;; esac")
        await model.reload()
        model.press(try key("tool"))
        try await wait("the floating frame") { self.model.runsByID["tool"]?.panel?.parts.isEmpty == false }
        return calls
    }

    func testAButtonWithConfirmWaitsInAFloatAndUndoRunsNothing() async throws {
        let calls = try await floatFrame("button=go\\ntitle=Go\\nshortcut=cmd+1\\nconfirm=Going\\n")
        let press = ActionKey(name: "1", isCommand: true)

        XCTAssertTrue(model.handleFloatKey(press, in: "tool"))

        let first = try XCTUnwrap(model.toasts.queue.first { $0.note.fix == .wait })
        XCTAssertEqual(first.note.words, "Going")
        model.toasts.press(first.id)
        XCTAssertEqual(model.runs.floating, ["tool"])
        XCTAssertEqual(model.runsByID["tool"]?.calls.contains { $0.handler == "go" }, false)

        XCTAssertTrue(model.handleFloatKey(press, in: "tool"))
        model.toasts.dismiss(try XCTUnwrap(model.toasts.queue.first { $0.note.fix == .wait }).id)
        try await wait("the call") { (try? String(contentsOfFile: calls, encoding: .utf8)) == "go\n" }
    }

    func testAKeyOfAButtonThatClosesEndsItsFloat() async throws {
        let calls = try await floatFrame("button=go\\ntitle=Go\\nshortcut=cmd+1\\n")

        XCTAssertTrue(model.handleFloatKey(ActionKey(name: "1", isCommand: true), in: "tool"))

        XCTAssertEqual(host.landings, ["tool"])
        try await wait("the call") { (try? String(contentsOfFile: calls, encoding: .utf8)) == "go\n" }
    }
}
