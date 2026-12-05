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

    func testItIsFoundInSearchAndLeavesThePanel() throws {
        let spot = try forget
        let defaults = Config(text: try String(contentsOf: repoSpots.deletingLastPathComponent().appendingPathComponent("app/defaults.toml"), encoding: .utf8))

        XCTAssertEqual(spot.name, "Forget everything")
        XCTAssertEqual(spot.subtitle, "Openspot")
        XCTAssertTrue(spot.reachesAccountKey)
        XCTAssertEqual(defaults.arrangement.isOnPanel(of: spot.id), false)
        XCTAssertNotEqual(defaults.arrangement.isInSearch(of: spot.id), false)
    }

    private func account(_ shown: String) throws {
        let real = tools.appendingPathComponent("openspot-real")
        try FileManager.default.moveItem(at: tools.appendingPathComponent("openspot"), to: real)
        try fake("openspot", "[ \"$1 $2\" = 'account show' ] && printf '\(shown)' && exit 0\nexec '\(real.path)' \"$@\"")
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
        XCTAssertEqual(output.tree.node("forget")?.block.value("confirm"), "Press again to forget everything")
        XCTAssertEqual(try part("trash", in: output).title, "Files go to the Trash. Your account leaves your other Macs too, since iCloud Keychain tells them.")
    }

    func testAnAccountWhoseWordsAreNotBackedUpGetsAWarningAndBackUpBeforeForget() async throws {
        try account("item=account\\nsignedIn=true\\nbackedUp=false\\nsync=true\\n")

        let output = try await forget.items(timeout: 60)

        XCTAssertEqual(output.tree.node("end")?.children, ["backup", "keep", "forget"])
        XCTAssertEqual(try part("backup", in: output).title, "Back up my words")
        XCTAssertEqual(try part("trash", in: output).title, "Files go to the Trash. Your account's words aren't backed up, so it leaves for good, from your other Macs too.")
    }

    func testABackedUpAccountGetsThePlainPage() async throws {
        try account("item=account\\nsignedIn=true\\nbackedUp=true\\nsync=true\\n")

        let output = try await forget.items(timeout: 60)

        XCTAssertEqual(output.tree.node("end")?.children, ["keep", "forget"])
        XCTAssertFalse(try XCTUnwrap(part("trash", in: output).title).contains("backed up"))
    }

    func testBackUpOpensTheAccountInSettings() async throws {
        _ = try await forget.answer("backup", timeout: 60)

        let opened = await app.opened
        XCTAssertEqual(opened, ["settings at account"])
        let forgets = await app.forgets
        XCTAssertEqual(forgets, 0)
    }

    func testForgetAsksTheAppToForget() async throws {
        _ = try await forget.answer("forget", timeout: 60)

        let forgets = await app.forgets
        XCTAssertEqual(forgets, 1)
    }

    func testKeepMeClosesThePageAndForgetsNothing() async throws {
        let effects = try recordEffects()

        _ = try await forget.answer("keep", timeout: 60)

        XCTAssertEqual(effects(), ["route close", "notify Glad you stayed"])
        let forgets = await app.forgets
        XCTAssertEqual(forgets, 0)
    }
}
