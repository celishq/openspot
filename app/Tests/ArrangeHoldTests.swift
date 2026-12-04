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

    private func spots(_ names: [String], off: [String]) async throws {
        for name in names + off { try script(name, toml: "title = '\(name.capitalized)'", "") }
        await model.reload()
        model.isShown = true
        for id in off { model.takeOffPanel(id) }
    }

    func testAHeldCommandCountsTheSpotsOffThePanelInTheHint() async throws {
        try await spots(["a"], off: ["b", "c"])

        holdOverThePanel()

        XCTAssertTrue(model.isArranging)
        XCTAssertEqual(model.hint, "2 spots are off the panel.")
    }

    func testAHeldCommandOffersNoKeyInTheHint() async throws {
        try await spots(["a"], off: [])

        holdOverThePanel()

        XCTAssertTrue(model.isArranging)
        XCTAssertEqual(model.hint, "")
    }

    func testArrangeFromAHeldCommandStaysAfterItsRelease() async throws {
        try await spots(["a"], off: ["b"])
        holdOverThePanel()

        model.arrange()
        model.hold([])

        XCTAssertTrue(model.arranging == .full)
        XCTAssertTrue(model.hint.hasPrefix("1 spot is off the panel. Drag it in to pin it."))
    }

    private func call(_ arguments: [String]) async throws -> CommandAnswer {
        let work = try XCTUnwrap(model.runs.api?.work(for: .test(arguments), input: { "" }))
        return await work()
    }

    func testPanelListPutsTheSpotsOffThePanelFirstAndPanelPinTakesTheFirstFreeSlot() async throws {
        try await spots(["a", "b"], off: ["c"])
        takeCalls()

        let list = try await call(["panel", "list"])
        XCTAssertEqual(list.output.components(separatedBy: "\n").filter { $0.hasPrefix("item=") }, ["item=c", "item=a", "item=b"])
        XCTAssertTrue(list.output.contains("item=c\ntitle=C\nicon="), list.output)
        XCTAssertTrue(list.output.contains("detail=Off the panel"))

        let pin = try await call(["panel", "pin", "c"])
        XCTAssertEqual(pin.output, "C is on the panel.\n")
        XCTAssertTrue(order.contains("c"))
        let again = try await call(["panel", "pin", "c"])
        XCTAssertEqual(again.errors, "C is on the panel already.\n")
        let gone = try await call(["panel", "pin", "nope"])
        XCTAssertEqual(gone.code, 1)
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
