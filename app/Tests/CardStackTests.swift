import XCTest
@testable import OpenspotCore

final class CardStackTests: PanelCase {
    private let deploy = "box=deploy\\nparent=pages\\n\\ntext=deploy-title\\nparent=deploy\\nvalue=Promote build 412?\\n\\ntext=deploy-left\\nparent=deploy\\nclass=hidden hint:flex\\nvalue=9m left\\n\\nbutton=reject\\nparent=deploy\\ntitle=Cancel\\nshortcut=backspace\\n\\nbutton=approve\\nparent=deploy\\ntitle=Promote\\nshortcut=cmd+return\\ndata.alert=deploy\\n\\n"
    private let disk = "box=disk\\nparent=pages\\n\\ntext=disk-title\\nparent=disk\\nvalue=Disk full\\n\\nbutton=clean\\nparent=disk\\ntitle=Clean\\nshortcut=cmd+return\\n\\n"
    private let empty = "box=empty\\nparent=pages\\n\\ntext=empty-title\\nparent=empty\\nvalue=Nothing\\n"

    private func openStack(pages: String? = nil) async throws {
        let frame = "frame=\\nclass=gap-inner\\n\\nbox=pages\\nrole=stack\\nclass=card:flex\\n\\n" + (pages ?? deploy + disk + empty)
        try script("one", toml: "title = 'One'", "true")
        try script("alerts", toml: "title = 'Alerts'\n[on]\n\"openspot.panel.open\" = true", """
        case "$1" in
          show) printf '\(frame)' ;;
          *) given=$(cat); printf '%s\\n%s\\n' "$1" "$given" >> '\(path("log"))' ;;
        esac
        """)
        try script("two", toml: "title = 'Two'", "true")
        await openPanel()
        try await wait("the stack") { self.run?.state.face.stack != nil }
        model.selection = .card(try XCTUnwrap(model.visible.firstIndex { $0.id == "alerts" }))
    }

    private var run: SpotRun? {
        model.runsByID["alerts"]
    }

    private func key(_ name: String, isCommand: Bool = false, isRepeat: Bool = false) -> Bool {
        model.handlePanelKey(ActionKey(name: name, isCommand: isCommand, isRepeat: isRepeat))
    }

    func testEachChildBoxOfAStackIsAPageUpToTwenty() {
        let boxes = (1...25).map { "box=p\($0)\nparent=pages\n\ntext=t\($0)\nparent=p\($0)\nvalue=\($0)\n" }.joined(separator: "\n")
        let frame = Frame(text: "frame=\nclass=gap-inner\n\nbox=pages\nrole=stack\n\ntext=loose\nparent=pages\nvalue=Loose\n\n" + boxes)

        XCTAssertEqual(frame.face.stack?.id, "pages")
        XCTAssertEqual(frame.face.stack?.pages, (1...20).map { "p\($0)" })
        XCTAssertNil(Frame(text: "frame=\nclass=gap-inner\n\nbox=pages\n\ntext=a\nparent=pages\nvalue=A\n").face.stack)
    }

    func testACardDrawsItsOwnFaceOnlyOnTheSizesThatItsFrameHas() async throws {
        try await openStack()
        let entry = try XCTUnwrap(model.visible.first { $0.id == "alerts" })
        let plain = try XCTUnwrap(model.visible.first { $0.id == "one" })
        let row = SpotsModel.Entry(spot: entry.spot, item: SpotItem(title: "Row", run: "row"))

        XCTAssertEqual(entry.face(on: entry.size)?.stack?.hasPages, true)
        XCTAssertNil(plain.face(on: plain.size))
        XCTAssertNil(row.face(on: .strip))
    }

    func testCommandAndADigitPressTheButtonsOfTheSelectedCard() async throws {
        try await openStack(pages: "box=tea\\nparent=pages\\n\\nbutton=pause\\nparent=tea\\nclass=grow\\ntitle=Pause\\nshortcut=cmd+1\\n\\nbutton=stop\\nparent=tea\\nclass=grow bg-bad\\ntitle=Stop\\nshortcut=cmd+2\\n\\n")

        XCTAssertTrue(key("2", isCommand: true))

        try await wait("the press of Stop") { (try? String(contentsOfFile: self.path("log"), encoding: .utf8))?.hasPrefix("stop") == true }
        XCTAssertFalse(key("3", isCommand: true))
        model.selection = .card(try XCTUnwrap(model.visible.firstIndex { $0.id == "one" }))
        XCTAssertFalse(key("1", isCommand: true))
    }

    func testAStackOfOnePageHasNoPagesToTurn() {
        let one = Frame(text: "frame=\nclass=gap-inner\n\nbox=pages\nrole=stack\n\nbox=a\nparent=pages\n").face.stack

        XCTAssertEqual(one?.pages, ["a"])
        XCTAssertEqual(one?.hasPages, false)
    }

    func testTheArrowsStepThePagesAndLeaveTheStackAtItsEnds() async throws {
        try await openStack()
        let card = model.selection

        XCTAssertTrue(key("right"))
        XCTAssertEqual(run?.stackPage, 1)
        XCTAssertEqual(model.selection, card)
        XCTAssertTrue(key("right"))
        XCTAssertEqual(run?.stackPage, 2)
        XCTAssertTrue(key("right"))
        XCTAssertNotEqual(model.selection, card)
        XCTAssertEqual(run?.stackPage, 2)

        model.selection = card
        XCTAssertTrue(model.turnPage(by: -2))
        XCTAssertEqual(run?.stackPage, 0)
        XCTAssertFalse(model.turnPage(by: -1))
        XCTAssertTrue(key("left"))
        XCTAssertNotEqual(model.selection, card)
    }

    func testADotShowsItsPageAndAPageKeepsItsPlaceWhenTheFrameChanges() async throws {
        try await openStack()

        model.turnPage(to: 1, of: "alerts")
        XCTAssertEqual(run?.stackPage, 1)
        run?.state = run!.state.with(face: Frame(text: "frame=\nclass=gap-inner\n\nbox=pages\nrole=stack\nclass=card:flex\n\nbox=new\nparent=pages\n\nbox=disk\nparent=pages\n").face)
        XCTAssertEqual(run?.stackPage, 1)
        XCTAssertEqual(run?.state.face.stack?.pages[run?.stackPage ?? 0], "disk")
    }

    func testCommandReturnAndBackspacePressTheButtonsOfTheShownPageWithThePage() async throws {
        try await openStack()

        XCTAssertTrue(key("return", isCommand: true))
        try await wait("the press") { self.log("log").contains("approve") }
        XCTAssertEqual(log("log"), ["approve", "input.openspot.item=deploy", "input.openspot.item.data.alert=deploy"])

        XCTAssertTrue(key("right"))
        XCTAssertTrue(key("return", isCommand: true))
        try await wait("the second press") { self.log("log").contains("clean") }
        XCTAssertEqual(log("log").suffix(2), ["clean", "input.openspot.item=disk"])

        XCTAssertFalse(key("backspace"))
    }

    func testAButtonOfAPageRunsItsActionWithThePage() async throws {
        try await openStack(pages: "box=deploy\\nparent=pages\\n\\nbutton=deploy-go\\nparent=deploy\\ntitle=Promote\\naction=approve\\nshortcut=cmd+return\\n\\n")

        XCTAssertTrue(key("return", isCommand: true))

        try await wait("the press") { self.log("log").contains("approve") }
        XCTAssertEqual(log("log"), ["approve", "input.openspot.item=deploy"])
    }

    func testReturnOpensTheSheetOfACardWhoseButtonTakesCommandReturn() async throws {
        try await openStack()

        XCTAssertTrue(key("return"))

        try await wait("the sheet") { self.model.openSheetID == "alerts" }
        XCTAssertFalse(log("log").contains("approve"))
    }

    func testReturnOpensTheRouteOfTheShownPageOverTheFirstSheet() async throws {
        try await openStack(pages: deploy + disk.replacingOccurrences(of: "parent=pages", with: "parent=pages\\naction=route push disk"))
        XCTAssertTrue(key("right"))

        XCTAssertTrue(key("return"))

        try await wait("the sheet of the page") { self.model.openSheetID == "alerts" && self.run?.route == "disk" }
        XCTAssertTrue(model.popPage())
        XCTAssertNil(run?.route)
        XCTAssertEqual(model.openSheetID, "alerts")
    }

    func testAButtonThatPushesARouteFromTheCardPutsTheFirstSheetBehindIt() async throws {
        takeCalls()
        try await openStack(pages: deploy + disk.replacingOccurrences(of: "title=Clean", with: "title=Clean\\naction=route push disk\\nclose=false"))
        XCTAssertTrue(key("right"))

        XCTAssertTrue(key("return", isCommand: true))

        try await wait("the sheet of the page") { self.model.openSheetID == "alerts" && self.run?.route == "disk" }
        XCTAssertTrue(model.popPage())
        XCTAssertNil(run?.route)
        XCTAssertEqual(model.openSheetID, "alerts")
    }

    func testTheRouteOfAnOnlyPageOpensWithNoSheetBehindIt() async throws {
        try await openStack(pages: disk.replacingOccurrences(of: "parent=pages", with: "parent=pages\\naction=route push disk"))

        XCTAssertTrue(key("return"))

        try await wait("the sheet of the page") { self.model.openSheetID == "alerts" && self.run?.route == "disk" }
        XCTAssertFalse(model.popPage())
    }

    func testAHeldKeyPressesNothing() async throws {
        try await openStack()

        XCTAssertTrue(key("return", isCommand: true, isRepeat: true))
        XCTAssertTrue(key("backspace"))
        try await wait("the press") { self.log("log").contains("reject") }
        XCTAssertFalse(log("log").contains("approve"))
    }

    func testTheHintNamesTheKeysAndTheWordsOfTheShownPage() async throws {
        try await openStack()

        XCTAssertEqual(model.hintLead, ["9m left"])
        XCTAssertTrue(model.hint.text.hasPrefix("⌘⏎ Promote   ⌫ Cancel"), model.hint.text)
        XCTAssertEqual(HintWords(model.hint.groups, lead: model.hintLead).groups.first, HintWords.Group(key: nil, words: "9m left"))

        XCTAssertTrue(key("right"))
        XCTAssertEqual(model.hintLead, [])
        XCTAssertTrue(model.hint.text.hasPrefix("⌘⏎ Clean"), model.hint.text)
        XCTAssertFalse(model.hint.text.contains("Cancel"))

        model.selection = .card(try XCTUnwrap(model.visible.firstIndex { $0.id == "one" }))
        XCTAssertEqual(model.hintLead, [])
    }

    func testTheHintLeavesOutTheKeysThatAFilledButtonShowsItself() async throws {
        let filled = "box=ship\\nparent=pages\\n\\nbutton=reject\\nparent=ship\\nclass=grow\\ntitle=Cancel\\nshortcut=backspace\\n\\nbutton=approve\\nparent=ship\\nclass=bg-accent\\ntitle=Ship\\nshortcut=cmd+return\\n\\n"
        try await openStack(pages: filled + disk)

        XCTAssertFalse(model.hint.text.contains("⌘⏎"), model.hint.text)
        XCTAssertFalse(model.hint.text.contains("⌫"), model.hint.text)
        XCTAssertTrue(key("return", isCommand: true))
        try await wait("the press") { self.log("log").contains("approve") }

        XCTAssertTrue(key("right"))
        XCTAssertTrue(model.hint.text.hasPrefix("⌘⏎ Clean"), model.hint.text)
    }

    func testAButtonThatShowsOnlyInTheHintTakesItsKey() async throws {
        try await openStack(pages: "box=note\\nparent=pages\\n\\ntext=words\\nparent=note\\nvalue=Done\\n\\nbutton=dismiss\\nparent=note\\nclass=hidden hint:flex\\ntitle=Dismiss\\nshortcut=backspace\\n\\n")

        XCTAssertEqual(run?.state.face.shown(in: Style.Variant.card(.strip), page: 0).contains("dismiss"), false)
        XCTAssertTrue(model.hint.text.hasPrefix("⌫ Dismiss"), model.hint.text)
        XCTAssertEqual(model.hintLead, [])
        XCTAssertTrue(key("backspace"))

        try await wait("the press") { self.log("log").contains("dismiss") }
    }

    func testAButtonTakesReturnOrBackspaceWithNoModifier() {
        XCTAssertEqual(ActionKey(text: "return"), ActionKey(name: "return"))
        XCTAssertEqual(ActionKey(text: "backspace")?.label, "⌫")
        XCTAssertEqual(BlockKind.faults(in: TextBlock(fields: [.init(key: "button", value: "go"), .init(key: "title", value: "Go"), .init(key: "shortcut", value: "backspace")])), [])
    }

    func testAButtonWithConfirmWaitsOnACardAndUndoRunsNothing() async throws {
        try await openStack(pages: "box=a\\nparent=pages\\n\\nbutton=wipe\\nparent=a\\ntitle=Wipe\\nshortcut=cmd+return\\nconfirm=Wiping\\nclose=false\\n\\nbox=b\\nparent=pages\\n\\ntext=t\\nparent=b\\nvalue=B\\n")

        XCTAssertTrue(key("return", isCommand: true))

        let first = try XCTUnwrap(model.toasts.queue.first { $0.note.fix == .wait })
        XCTAssertEqual(first.note.words, "Wiping")
        model.toasts.press(first.id)
        XCTAssertEqual(run?.calls.contains { $0.handler == "wipe" }, false)

        XCTAssertTrue(key("return", isCommand: true))
        XCTAssertTrue(key("right"))
        model.toasts.dismiss(try XCTUnwrap(model.toasts.queue.first { $0.note.fix == .wait }).id)

        try await wait("the press, with the page it was made on") { self.log("log") == ["wipe", "input.openspot.item=a"] }
        XCTAssertEqual(host.dismissals, 0)
    }

    func testAButtonOfACardClosesThePanelUnlessItSaysClose() async throws {
        try await openStack(pages: "box=a\\nparent=pages\\n\\nbutton=stay\\nparent=a\\ntitle=Stay\\nshortcut=cmd+1\\nclose=false\\n\\nbutton=go\\nparent=a\\ntitle=Go\\nshortcut=cmd+2\\n")

        XCTAssertTrue(key("1", isCommand: true))
        XCTAssertEqual(host.dismissals, 0)
        XCTAssertTrue(key("2", isCommand: true))

        XCTAssertEqual(host.dismissals, 1)
        try await wait("both presses") { Set(self.log("log")).isSuperset(of: ["stay", "go"]) }
    }
}
