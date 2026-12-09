import XCTest
@testable import OpenspotCore

@MainActor
final class ArrangeHoldTests: PanelCase {
    private var order: [String] {
        model.visible.map(\.id)
    }

    private var reading: [String] {
        zip(model.visible, model.placements).sorted { ($0.1.cell.row, $0.1.cell.column) < ($1.1.cell.row, $1.1.cell.column) }.map(\.0.id)
    }

    private func holdOverThePanel() {
        model.hold([.command])
        model.point(at: .panel(CGPoint(x: model.placements[0].rect.midX, y: model.placements[0].rect.midY)))
    }

    private func holdOverTheField() {
        model.hold([.command])
        model.point(at: .field)
    }

    private func spots(_ names: [String], off: [String]) async throws {
        for name in names + off { try script(name, toml: "title = '\(name.capitalized)'", "") }
        await model.reload()
        model.isShown = true
        for id in off { model.takeOffPanel(id) }
    }

    func testAHeldCommandArrangesAndItsHintCountsTheSpotsOffThePanel() async throws {
        try await spots(["a"], off: [])
        holdOverThePanel()
        XCTAssertTrue(model.isArranging)
        XCTAssertEqual(model.hint, "")
        model.hold([])

        try await spots([], off: ["b", "c"])
        holdOverThePanel()

        XCTAssertTrue(model.isArranging)
        XCTAssertEqual(model.hint, "2 spots are off the panel.")
    }

    func testArrangeFromAHeldCommandStaysAfterItsRelease() async throws {
        try await spots(["a"], off: ["b"])
        holdOverThePanel()

        model.arrange()
        model.hold([])

        XCTAssertTrue(model.arranging == .library)
        XCTAssertTrue(model.hint.hasPrefix("1 spot is off the panel. Pick one and press Space to put it on the panel."))
    }

    func testUndoInAHeldArrangeTakesBackAMoveThroughTheLibrarysUndo() async throws {
        try await spots(["a", "b"], off: [])
        holdOverThePanel()
        XCTAssertEqual(model.arranging, .quick)
        let home = model.placements.map(\.cell)

        model.moveSpot("b", to: PanelCell(row: model.panel.rows - 1, column: 0))
        XCTAssertNotEqual(model.placements.map(\.cell), home)

        model.undoArrange()
        XCTAssertEqual(model.placements.map(\.cell), home)
    }

    func testAHeldCommandOverTheSearchFieldArrangesOnlyWithNoTextAndNoKey() async throws {
        try await spots(["a"], off: [])
        holdOverTheField()
        XCTAssertEqual(model.arranging, .quick)
        model.hold([])

        model.search("a")
        holdOverTheField()
        XCTAssertFalse(model.isArranging, "with text")
        model.hold([])
        model.search("")

        model.hold([.command])
        _ = model.handleKey(ActionKey(name: "k", isCommand: true))
        model.point(at: .field)
        XCTAssertFalse(model.isArranging, "after a key")
    }

    private func call(_ arguments: [String]) async throws -> CommandAnswer {
        let work = try XCTUnwrap(model.runs.api?.work(for: .test(arguments), input: { "" }))
        return await work()
    }

    func testPanelListPutsTheSpotsOffThePanelFirst() async throws {
        try await spots(["a", "b"], off: ["c"])
        takeCalls()

        let list = try await call(["panel", "list"])
        XCTAssertEqual(list.output.components(separatedBy: "\n").filter { $0.hasPrefix("item=") }, ["item=c", "item=a", "item=b"])
        XCTAssertTrue(list.output.contains("item=c\ntitle=C\nicon="), list.output)
        XCTAssertTrue(list.output.contains("detail=Off the panel"))
    }

    func testPanelTopPutsASpotFirstAndTheOthersMoveAlong() async throws {
        try await spots(["a", "b", "c"], off: ["d"])
        takeCalls()

        let onPanel = try await call(["panel", "top", "c"])
        XCTAssertEqual(onPanel.output, "C is at the top of the panel.\n", onPanel.errors)
        XCTAssertEqual(reading, ["c", "a", "b"])

        let offPanel = try await call(["panel", "top", "d"])
        XCTAssertEqual(offPanel.code, 0, offPanel.errors)
        XCTAssertEqual(reading, ["d", "c", "a", "b"])

        let gone = try await call(["panel", "top", "nope"])
        XCTAssertEqual(gone.code, 1)
        XCTAssertEqual(gone.errors, "You have no spot `nope` to put on top. Run `openspot panel list` to see each one.\n")
    }

    func testPanelOffTakesASpotOffThePanel() async throws {
        try await spots(["a", "b"], off: ["c"])
        takeCalls()

        let off = try await call(["panel", "off", "a"])
        XCTAssertEqual(off.output, "A is off the panel.\n", off.errors)
        XCTAssertEqual(reading, ["b"])

        let gone = try await call(["panel", "off", "c"])
        XCTAssertEqual(gone.code, 1)
        XCTAssertEqual(gone.errors, "You have no spot `c` on the panel. Run `openspot panel list` to see each one.\n")
    }

    func testPanelTopWithSelectClearsTheSearchAndSelectsTheCard() async throws {
        try await spots(["a", "b"], off: ["c"])
        takeCalls()
        model.search("C")

        let topped = try await call(["panel", "top", "c", "--select"])

        XCTAssertEqual(topped.code, 0, topped.errors)
        XCTAssertEqual(model.searchText, "")
        XCTAssertEqual(model.selectedEntry?.id, "c")
    }

    func testPanelTopOnAFullPanelMovesTheLastSpotsOffIt() async throws {
        try await spots((0..<40).map { "s\($0)" }, off: ["z"])
        takeCalls()
        let full = model.visible.map(\.id)

        let topped = try await call(["panel", "top", "z"])

        XCTAssertEqual(topped.code, 0, topped.errors)
        XCTAssertEqual(reading.first, "z")
        let gone = full.filter { !self.model.visible.map(\.id).contains($0) }
        XCTAssertFalse(gone.isEmpty)
        XCTAssertTrue(topped.output.hasPrefix("Z is at the top of the panel. Moved "), topped.output)
        XCTAssertTrue(gone.allSatisfy { topped.output.contains($0.capitalized) }, topped.output)
    }
}
