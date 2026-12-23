import XCTest
@testable import OpenspotCore

@MainActor
final class CardShapeTests: PanelCase {
    override func script(_ name: String, toml: String, _ body: String) throws {
        try TestSpot(toml: toml, body: "\(body)").write(to: spots.spotFile(name))
    }

    func testASizeListGivesTheFirstSizeAndArrangeOffersOnlyTheListedSizes() async throws {
        try script("alerts", toml: "title = 'Alerts'\nsize = ['strip', 'large']", "")
        try await model.reloadOnPanel()

        let card = try XCTUnwrap(model.card(id: "alerts"))
        XCTAssertEqual(card.size, .strip)
        XCTAssertEqual(model.sizes(of: card), [.strip, .large])
    }

    func testOneSizeKeepsOfferingEverySize() async throws {
        try script("wide", toml: "title = 'Wide'\nsize = 'square'", "")
        try await model.reloadOnPanel()

        let card = try XCTUnwrap(model.card(id: "wide"))
        XCTAssertEqual(card.size, .square)
        XCTAssertEqual(model.sizes(of: card), SpotSize.all)
    }

    func testAChosenSizeThatTheListLeavesOutGivesTheFirstSize() async throws {
        try script("alerts", toml: "title = 'Alerts'\nsize = ['strip', 'large']", "")
        try model.files.config.write(SpotChoices(choices: [SpotChoices.Choice(id: "alerts", size: .small)]))
        try await model.reloadOnPanel()

        XCTAssertEqual(model.card(id: "alerts")?.size, .strip)
    }

    func testRowsOnTheHeadSetTheHeightOfTheCardAndAChangeMovesIt() async throws {
        let rows = folder.appendingPathComponent("rows")
        try "3".write(to: rows, atomically: true, encoding: .utf8)
        try script("alerts", toml: "title = 'Alerts'\nsize = ['strip', 'large']", "printf 'frame=\\nrows=%s\\n\\ntext=t\\nvalue=Hi\\n' \"$(cat '\(rows.path)')\"")
        try script("after", toml: "title = 'After'\nsize = 'strip'", "")
        try placeInOrder(["alerts", "after"])
        try await model.reloadOnPanel()
        model.runsByID["alerts"]?.show(need: .change)
        try await wait("three rows") { self.placement(of: "alerts")?.size == SpotSize(columns: 4, rows: 3) }
        XCTAssertEqual(placement(of: "after")?.row, 3)
        XCTAssertEqual(model.sizes(of: try XCTUnwrap(model.card(id: "alerts"))), [SpotSize(columns: 4, rows: 3)])

        try "1".write(to: rows, atomically: true, encoding: .utf8)
        model.runsByID["alerts"]?.show(need: .change)

        try await wait("one row") { self.placement(of: "alerts")?.size == .strip }
        XCTAssertEqual(placement(of: "after")?.row, 1)
    }

    func testRowsOutsideOneToFourIsAFault() {
        XCTAssertEqual(FrameCheck(text: "frame=\nrows=5\n\ntext=t\nvalue=Hi\n").partFaults, ["the root has rows=5, which takes a whole number from 1 to 4"])
        XCTAssertEqual(FrameCheck(text: "frame=\nrows=4\n\ntext=t\nvalue=Hi\n").partFaults, [])
        XCTAssertNil(Frame(text: "frame=\nrows=0\n").shape.rows)
    }

    func testAFrameWithNoBlocksTakesNoRoomAndTheCardsAfterItCloseUp() async throws {
        let shown = folder.appendingPathComponent("shown")
        try "".write(to: shown, atomically: true, encoding: .utf8)
        try script("alerts", toml: "title = 'Alerts'\nsize = ['strip', 'large']", "if [ -s '\(shown.path)' ]; then printf 'frame=\\nrows=2\\nclass=flex-col\\n\\ntext=t\\nvalue=Hi\\n'; else printf 'frame=\\nrows=2\\n'; fi")
        try script("after", toml: "title = 'After'\nsize = 'strip'", "")
        try placeInOrder(["alerts", "after"])
        try await model.reloadOnPanel()
        model.runsByID["alerts"]?.show(need: .change)

        try await wait("the empty card to leave") { self.placement(of: "alerts") == nil }
        XCTAssertEqual(placement(of: "after")?.row, 0)
        XCTAssertEqual(model.visible.map(\.id), ["after"])

        try "yes".write(to: shown, atomically: true, encoding: .utf8)
        model.runsByID["alerts"]?.show(need: .change)

        try await wait("the card to come back") { self.placement(of: "alerts")?.size == SpotSize(columns: 4, rows: 2) }
        XCTAssertEqual(placement(of: "after")?.row, 2)
    }

    func testArrangeShowsAnEmptyCardAtItsPlace() async throws {
        try script("alerts", toml: "title = 'Alerts'\nsize = ['strip', 'large']", "printf 'frame=\\n'")
        try script("after", toml: "title = 'After'\nsize = 'strip'", "")
        try placeInOrder(["alerts", "after"])
        try await model.reloadOnPanel()
        model.runsByID["alerts"]?.show(need: .change)
        try await wait("the empty card to leave") { self.placement(of: "alerts") == nil }

        model.openHub()

        XCTAssertEqual(placement(of: "alerts")?.row, 0)
        XCTAssertEqual(placement(of: "after")?.row, 1)
    }

    func testAValueKeptWhileThePanelIsClosedShowsOnTheFirstOpen() async throws {
        try """
        export default {
          async show(_, env) {
            const kept = await env.cache.get("kept")
            return kept ? `frame=\\nrows=2\\nclass=flex-col\\n\\ntext=t\\nvalue=${kept.value}\\n` : "frame=\\nrows=2\\nclass=flex-col\\n"
          },
          async keep({ value }, env) {
            await env.cache.set("kept", value)
          },
        }
        """.writeInline(to: spots.spotFile("kept", extension: "js"), toml: "title = 'Kept'\nsize = 'strip'\n[on]\n\"openspot.panel.open\" = true\n[actions.keep]\ninputs.value = 'text'")
        try script("after", toml: "title = 'After'\nsize = 'strip'", "")
        try placeInOrder(["kept", "after"])
        takeCalls()
        try await model.reloadOnPanel()
        model.panelWillShow()
        try await wait("the empty card") { self.model.runsByID["kept"]?.shownAnswer?.time != nil && self.placement(of: "after") != nil }
        XCTAssertNil(placement(of: "kept"))
        model.panelWillHide()
        model.panelDidHide()

        let api = try XCTUnwrap(model.runs.api)
        let request = CommandRequest(arguments: ["spot", "run", "kept", "keep", "value=Hi"], folder: folder.path)
        let work = try XCTUnwrap(api.work(for: api.admit(try XCTUnwrap(api.call(of: request)), request: request), request: request))
        let kept = await work()
        XCTAssertEqual(kept.code, 0, kept.errors)
        model.panelWillShow()

        try await wait("the card on the first open") { self.placement(of: "kept") != nil }
        XCTAssertEqual(model.runsByID["kept"]?.state.face.node("t")?.value, "Hi")
    }

    func testATitleKeepsTheCardOnThePanel() {
        XCTAssertTrue(Frame(text: "frame=\nrows=2\nclass=gap-inner\n").shape.isEmpty)
        XCTAssertFalse(Frame(text: "frame=\ntitle=Alerts\n").shape.isEmpty)
        XCTAssertFalse(Frame(text: "frame=\n\ntext=t\nvalue=Hi\n").shape.isEmpty)
        XCTAssertFalse(Frame(text: "").shape.isEmpty)
    }

    private func placeInOrder(_ ids: [String]) throws {
        let choices = ids.enumerated().map { row, id in
            var choice = SpotChoices.Choice(id: id)
            choice.cells = [model.panel.columns: PanelCell(row: row, column: 0)]
            return choice
        }
        try model.files.config.write(SpotChoices(choices: choices))
    }

    private func placement(of id: String) -> SpotPlacement? {
        model.visible.firstIndex { $0.id == id }.flatMap { index in model.placements.first { $0.index == index } }
    }

    private var paged: SpotRun? {
        model.runsByID["paged"]
    }

    private var isOnPanel: Bool {
        model.visible.contains { $0.id == "paged" }
    }

    private func openPaged() async throws {
        try script("paged", toml: "title = 'Paged'\ndetail = 'Its own words'\nsize = 'strip'\n[on]\n\"openspot.panel.open\" = true\n\"openspot.sheet.open\" = true", """
        given=$(cat)
        if [ -f '\(path("gone"))' ]; then printf 'frame=\\n'; exit; fi
        case "$given" in
          *openspot.route=one*) printf 'frame=\\ntitle=One\\nclass=gap-inner\\n\\ntext=page\\nvalue=Page\\n' ;;
          *) printf 'frame=\\nrows=2\\nclass=gap-inner\\n\\ntext=face\\nvalue=Face\\n' ;;
        esac
        """)
        try script("after", toml: "title = 'After'\nsize = 'strip'", "true")
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()
        try await wait("the card's face") { self.paged?.state.face.node("face") != nil }
    }

    func testTheCardKeepsItsFaceAndItsRowsWhileAPageOfItsSheetLoadsAndShows() async throws {
        try await openPaged()
        let card = try XCTUnwrap(model.card(id: "paged"))

        model.push(FlowSheet(spot: "paged", route: "one", title: "One"))

        XCTAssertNotNil(card.state.face.node("face"))
        XCTAssertEqual(card.shownState.title, "Paged")
        try await wait("the page") { self.paged?.panel?.tree.node("page") != nil }
        XCTAssertNotNil(card.state.face.node("face"))
        XCTAssertEqual(model.card(id: "paged")?.size.rows, 2)
        XCTAssertEqual(paged?.sheetState.title, "One")
    }

    func testAnEmptyFrameClosesTheOpenSheetOnItsLastWordsAndTheCardIsGoneFirst() async throws {
        for route in [nil, "one"] {
            try await openPaged()
            model.push(FlowSheet(spot: "paged", route: route))
            let shown = route == nil ? "face" : "page"
            try await wait("the sheet") { self.model.openSheetID == "paged" && self.paged?.panel?.tree.node(shown) != nil }
            host.heldEnds = []
            try "".write(toFile: path("gone"), atomically: true, encoding: .utf8)

            paged?.show(need: .change)

            try await wait("the sheet closes") { self.model.openSheetID == nil }
            XCTAssertFalse(isOnPanel)
            XCTAssertNotNil(model.closingSheet?.page.panel?.tree.node(shown))
            let ends = host.heldEnds ?? []
            host.heldEnds = nil
            ends.forEach { $0() }
            try FileManager.default.removeItem(atPath: path("gone"))
        }
    }

    func testAFrameWhoseEveryBlockIsHiddenOnTheCardTakesNoRoom() {
        XCTAssertTrue(Frame(text: "frame=\nclass=gap-0\n\nbox=a\nclass=card:hidden\n\ntext=t\nparent=a\nvalue=Hi\n").shape.isEmpty)
        XCTAssertFalse(Frame(text: "frame=\ntitle=A\n\nbox=a\nclass=card:hidden\n").shape.isEmpty)
        XCTAssertFalse(Frame(text: "frame=\n\nbox=a\nclass=card:hidden\n\ntext=t\nvalue=Hi\n").shape.isEmpty)
    }
}
