import XCTest
@testable import OpenspotCore

final class ForgetSpotTests: BuiltInCase {
    private var forget: Spot {
        get throws {
            try spot("forget")
        }
    }

    private func part(_ id: String, in output: Frame) throws -> SpotPart {
        try XCTUnwrap(output.parts.first { $0.id == id })
    }

    func testItIsFoundInSearchAndLeavesTheGrid() throws {
        let spot = try forget
        let defaults = Config(text: try String(contentsOf: repoSpots.deletingLastPathComponent().appendingPathComponent("app/defaults.toml"), encoding: .utf8))

        XCTAssertEqual(spot.name, "Forget everything")
        XCTAssertEqual(spot.subtitle, "Openspot")
        XCTAssertTrue(spot.reachesAccountKey)
        XCTAssertEqual(defaults.arrangement.isOnGrid(of: spot.id), false)
        XCTAssertNotEqual(defaults.arrangement.isInSearch(of: spot.id), false)
    }

    func testThePageNamesWhatGoesUnderItsDrawingWithKeepMeOnEsc() async throws {
        let output = try await forget.items(timeout: 60)

        XCTAssertEqual(try part("title", in: output).title, "Breaking up with Openspot?")
        XCTAssertEqual(output.tree.node("note")?.icon?.image.map { URL(fileURLWithPath: $0).lastPathComponent }, "broken-heart.svg")
        XCTAssertEqual(output.tree.node("gone")?.children, ["spots", "settings", "caches", "keys"])
        XCTAssertEqual(output.tree.node("end")?.children, ["keep", "forget"])
        XCTAssertEqual(try part("keep", in: output).title, "Keep me")
        XCTAssertEqual(try part("keep", in: output).key, ActionKey(name: "escape"))
        XCTAssertEqual(try part("forget", in: output).title, "Forget everything")
        XCTAssertTrue(try XCTUnwrap(part("trash", in: output).title).contains("other Macs"))
    }

    func testTheFirstPressAsksForASecondAndOnlyTheSecondForgets() async throws {
        let asked = try await forget.answer("forget", timeout: 60)
        let first = await app.forgets

        _ = try await forget.answer("sure", timeout: 60)

        XCTAssertEqual(first, 0)
        XCTAssertEqual(asked.tree.node("end")?.children, ["keep", "sure"])
        XCTAssertEqual(try part("sure", in: asked).title, "Press again to forget everything")
        let forgets = await app.forgets
        XCTAssertEqual(forgets, 1)
    }

    func testKeepMeClosesThePageAndForgetsNothing() async throws {
        let effects = try recordEffects()

        _ = try await forget.answer("keep", timeout: 60)

        XCTAssertEqual(effects(), ["route close", "toast Glad you stayed"])
        let forgets = await app.forgets
        XCTAssertEqual(forgets, 0)
    }
}
