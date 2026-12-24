import XCTest
@testable import OpenspotCore

@MainActor
final class ParkTests: PanelCase {
    private var clock = FakeClock()
    private let close = ActionKey(name: "w", isCommand: true)

    override var runClock: RunClock {
        clock.value
    }

    override func setUp() async throws {
        try await super.setUp()
        try script("parts", toml: "title = 'Parts'", "printf 'frame=\\nclass=gap-inner\\n\\ntext=a\\nvalue=A\\n'")
        try script("other", toml: "title = 'Other'", "printf 'item=o\\ntitle=Other\\n'")
        await model.reload()
        model.isShown = true
        model.panelWillShow()
    }

    private func openParts() async throws {
        model.pushFirst("parts", moving: true)
        try await wait("the open parts") { self.model.openSheetID == "parts" && self.model.openParts != nil && self.model.transition.phase == .open }
    }

    private func openOther() async throws {
        model.pushFirst("other", moving: true)
        try await wait("the open other") { self.model.openSheetID == "other" }
    }

    private func clickOutside() {
        model.panelWillHide()
        model.panelDidHide()
    }

    private func reopen() {
        model.isShown = true
        model.panelWillShow()
    }

    func testAClickOutsideKeepsTheSheetOfPartsAndAReopenShowsItWithNoMotion() async throws {
        try await openParts()

        clickOutside()
        XCTAssertEqual(model.openSheetID, "parts")
        XCTAssertNil(model.runs.openID)
        XCTAssertNotNil(model.openParts)
        clock.advance(by: 30)
        host.motions = []
        reopen()

        XCTAssertEqual(model.openSheetID, "parts")
        XCTAssertNotNil(model.openParts)
        XCTAssertEqual(model.runs.openID, "parts")
        XCTAssertEqual(model.transition.phase, .open)
        XCTAssertEqual(host.motions.compactMap { $0 }, [])
    }

    func testAReopenSelectsTheTextThatCameBack() async throws {
        model.search("ban")
        let selections = model.textSelections

        clickOutside()
        reopen()

        XCTAssertEqual(model.searchText, "ban")
        XCTAssertEqual(model.textSelections, selections + 1)
    }

    func testALinkPastedInASheetIsGoneAfterAReopenAndOtherTextStays() async throws {
        try await openOther()
        model.search("https://shop.example/p/1")
        clickOutside()
        reopen()
        XCTAssertEqual(model.openSheetID, "other")
        XCTAssertEqual(model.searchText, "")

        model.search("oth")
        clickOutside()
        reopen()
        XCTAssertEqual(model.searchText, "oth")
    }

    func testALinkPastedInASheetIsGoneOnceTheSheetClosesAndOpensAgain() async throws {
        try await openOther()
        model.search("https://shop.example/p/1")
        model.closeSheet(moving: true)
        try await wait("the panel") { self.model.openSheetID == nil }
        try await openOther()
        XCTAssertEqual(model.searchText, "")
    }

    func testAReopenAfterTheRestoreTimeOpensAnEmptySearch() async throws {
        model.search("ban")
        try await openOther()

        clickOutside()
        clock.advance(by: Park.restoreTime + 1)
        reopen()

        XCTAssertEqual(model.searchText, "")
        XCTAssertNil(model.openSheetID)
        XCTAssertNil(model.flow.current)
    }

    func testAReopenJustInsideTheRestoreTimeStillRestores() async throws {
        model.search("ban")

        clickOutside()
        clock.advance(by: Park.restoreTime - 1)
        reopen()

        XCTAssertEqual(model.searchText, "ban")
    }

    func testEscToTheEndStartsTheNextOpenClean() async throws {
        try await openParts()

        XCTAssertTrue(model.handleKey(escape))
        try await wait("the panel") { self.model.openSheetID == nil }
        XCTAssertTrue(model.handleKey(escape))
        XCTAssertEqual(host.dismissals, 1)
        reopen()

        XCTAssertNil(model.openSheetID)
        XCTAssertNil(model.flow.current)
    }

    func testCommandWClosesThePanelFromASheetAndTheNextOpenIsEmpty() async throws {
        model.search("ban")
        try await openOther()

        XCTAssertTrue(model.handleKey(close))
        XCTAssertEqual(host.dismissals, 1)
        reopen()

        XCTAssertEqual(model.searchText, "")
        XCTAssertNil(model.openSheetID)
    }

    func testCommandWClosesThePanelFromThePanelWithText() async throws {
        model.search("ban")

        XCTAssertTrue(model.handleKey(close))
        reopen()

        XCTAssertEqual(host.dismissals, 1)
        XCTAssertEqual(model.searchText, "")
    }

    func testAnActionThatClosesThePanelParksTheSession() async throws {
        model.search("ban")

        model.hidePanel(after: .close)
        reopen()

        XCTAssertEqual(host.dismissals, 1)

        XCTAssertEqual(model.searchText, "ban")
    }

    func testOpeningAnotherSpotWhileParkedShowsThatSpotAlone() async throws {
        try await openParts()
        clickOutside()

        XCTAssertTrue(model.open("other"))
        XCTAssertNil(model.flow.current)
        reopen()

        try await wait("the other sheet") { self.model.openSheetID == "other" }
        XCTAssertEqual(model.flow.pages.map(\.spot), ["other"])
    }

    func testEscInARestoredSheetGoesToThePanelAndThenEndsTheSession() async throws {
        try await openParts()
        clickOutside()
        reopen()
        try await wait("the parts again") { self.model.openSheetID == "parts" }

        XCTAssertTrue(model.handleKey(escape))
        try await wait("the panel") { self.model.openSheetID == nil }
        XCTAssertEqual(host.dismissals, 0)
        XCTAssertTrue(model.handleKey(escape))

        XCTAssertEqual(host.dismissals, 1)
        reopen()
        XCTAssertNil(model.openSheetID)
    }

    func testTheRestoreTimeOfTheConfigDecidesHowLongAParkedPlaceWaits() async throws {
        _ = try model.files.config.change { $0.set(restoreWithin: "5 minutes") }
        await model.reload()
        model.search("ban")

        clickOutside()
        clock.advance(by: 200)
        reopen()

        XCTAssertEqual(model.searchText, "ban")
    }

    func testTheUndoAndRestoreTimesAreChoicesOfGeneralAndAnUnknownOneIsAFault() throws {
        let cases: [(setting: AppSetting, value: String, choices: [String], key: String)] = [
            (.undo, "10 seconds", ["5 seconds", "10 seconds", "20 seconds", "30 seconds"], "undo-within"),
            (.restore, "90 seconds", ["30 seconds", "90 seconds", "5 minutes", "1 hour"], "restore-within")
        ]

        for (setting, value, choices, key) in cases {
            let row = try XCTUnwrap(AppSetting.rows([setting: value]).first, key)
            XCTAssertEqual(row.section, .general, key)
            XCTAssertEqual(row.choices, choices, key)
            XCTAssertEqual(Config(text: "\(key) = \"forever\"\n").faults, ["config.toml: \(key) is \(choices.map { "\"\($0)\"" }.joined(separator: ", "))."], key)
        }
        XCTAssertEqual(Config().undoTime, 5)
        XCTAssertEqual(Config(text: "undo-within = \"30 seconds\"\n").undoTime, 30)
        XCTAssertEqual(Config(text: "restore-within = \"1 hour\"\n").restoreTime, 3600)
    }

    func testADragOntoTheHiddenPanelDoesNotBringBackTheParkedSheet() async throws {
        try await openParts()
        model.search("ban")
        clickOutside()

        model.prepareForDrag()
        reopen()

        XCTAssertNil(model.openSheetID)
    }

    func testARevealOfACardWhileParkedShowsTheCardAndNotTheParkedSheet() async throws {
        try await openParts()
        clickOutside()

        XCTAssertTrue(model.showCard("other"))
        try await wait("the panel") { self.model.isShown }

        XCTAssertNil(model.openSheetID)
        XCTAssertEqual(model.selectedEntry?.id, "other")
    }

    func testACommandKeyWhileHiddenKeepsTheRestoreTime() async throws {
        try script("ping", toml: "title = 'Ping'\n[actions.ping]\ntitle = 'Ping'", "true")
        await model.reload()
        model.search("ban")
        clickOutside()

        model.press(GlobalKey(spot: "ping", command: "ping", shortcut: try XCTUnwrap(Shortcut(text: "ctrl+p"))))
        clock.advance(by: Park.restoreTime + 1)
        reopen()

        XCTAssertEqual(model.searchText, "")
    }

    func testAStayingSheetKeepsItsLastAnswerThroughAParkAndIsAskedAgainOnShow() async throws {
        let asks = folder.appendingPathComponent("asks").path
        try script("stays", toml: "title = 'Stays'\nstay = true", """
        . "$OPENSPOT_SH"
        main() { echo "$1" >> '\(asks)'; printf 'item=s\\ntitle=Stays\\n'; }
        openspot_serve main "$@"
        """)
        await model.reload()
        model.pushFirst("stays", moving: true)
        try await wait("the open stays") { self.model.openSheetID == "stays" && self.model.transition.phase == .open && self.titles == ["Stays"] }
        let first = ((try? String(contentsOfFile: asks, encoding: .utf8)) ?? "").split(separator: "\n").count

        clickOutside()
        XCTAssertEqual(model.openSheetID, "stays")
        XCTAssertEqual(titles, ["Stays"])
        host.motions = []
        model.panelWillShow()

        XCTAssertEqual(model.openSheetID, "stays")
        XCTAssertEqual(titles, ["Stays"])
        XCTAssertEqual(host.motions.compactMap { $0 }, [])
        try await wait("the ask on show") { ((try? String(contentsOfFile: asks, encoding: .utf8)) ?? "").split(separator: "\n").count > first }
        XCTAssertEqual(titles, ["Stays"])
    }

    func testCommandWOnAStayingSheetDropsItsAnswerAndTheNextOpenIsEmpty() async throws {
        try script("stays", toml: "title = 'Stays'\nstay = true", """
        . "$OPENSPOT_SH"
        main() { printf 'item=s\\ntitle=Stays\\n'; }
        openspot_serve main "$@"
        """)
        await model.reload()
        model.pushFirst("stays", moving: true)
        try await wait("the open stays") { self.model.openSheetID == "stays" && self.model.transition.phase == .open && self.titles == ["Stays"] }

        XCTAssertTrue(model.handleKey(close))
        XCTAssertNil(model.openSheetID)
        XCTAssertEqual(model.runsByID["stays"]?.isParked, false)
        XCTAssertNil(model.runsByID["stays"]?.shownAnswer?.time)
        reopen()

        XCTAssertNil(model.openSheetID)
        XCTAssertNil(model.flow.current)
    }

    func testAParkThatRunsPastTheRestoreTimeDropsTheKeptAnswer() async throws {
        try await openParts()
        clickOutside()
        XCTAssertNotNil(model.runsByID["parts"]?.panel)

        clock.advance(by: Park.restoreTime + 1)
        reopen()

        XCTAssertNil(model.openSheetID)
        XCTAssertEqual(model.runsByID["parts"]?.isParked, false)
    }

    func testAParkedSheetThatFloatsFromTheMenuBarIsNotOpenedInThePanelAgain() async throws {
        try await openParts()
        clickOutside()

        model.openFromMenuBar("parts")
        try await wait("the float") { self.model.runs.floating.contains("parts") }
        reopen()

        XCTAssertNil(model.openSheetID)
    }
}
