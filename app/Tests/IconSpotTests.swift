import XCTest
@testable import OpenspotCore

final class IconSpotTests: BuiltInCase {
    private var icon: Spot {
        get throws {
            try spot("icon")
        }
    }

    private func call(_ arguments: [String]) async throws {
        let names = ["draw": "spot", "file": "spot", "reset": "spot", "drawer": "openspot.value", "picture": "files"]
        let input = arguments.dropFirst().map { "input.\(names[arguments[0]] ?? "openspot.value")=\($0)\n" }.joined()
        guard ["draw", "file"].contains(arguments[0]) else {
            try await icon.perform(arguments[0], input: input.isEmpty ? nil : input, timeout: 60)
            return
        }
        runs.take(try SpotsFolder(url: root.appendingPathComponent("none"), core: repoSpots).scan())
        let sheet = try XCTUnwrap(runs.sheets["openspot/icon"])
        _ = try await sheet.answer(to: Message(arguments[0], inputs: arguments.dropFirst().map { TextBlock.Field(key: "spot", value: $0) }), key: "call:\(arguments[0])")
    }

    override func tearDown() async throws {
        runs.quit()
        try await super.tearDown()
    }

    private func view() async throws -> TextBlock {
        let output = try await icon.items(timeout: 60)
        let board = try XCTUnwrap(output.tree.node("drawer"))
        XCTAssertEqual(board.kind.name, "board")
        return board.block
    }

    private var saved: String? {
        file.read().setting("icon", of: "weather")
    }

    private let empty = String(repeating: ".", count: 81)

    func testItShowsNowhereAndTakesPictures() throws {
        let icon = try icon

        XCTAssertEqual(icon.offeredActions, [])
        XCTAssertTrue(icon.takesDrops)
    }

    func testChangeIconOpensTheDrawerSheetOnThatCardsSpotWithItsButtons() async throws {
        try await call(["draw", "weather"])

        let opened = await app.opened
        let output = try await icon.items(timeout: 60)
        let view = try await self.view()
        XCTAssertEqual(opened, ["open openspot/icon"])
        XCTAssertEqual(output.root?.value("title"), "weather")
        XCTAssertEqual(view.value("dots"), empty)
        XCTAssertEqual(output.parts.filter { $0.kind == "button" }.map(\.id), ["clear", "save"])
    }

    func testAStrokeKeepsADraftThatSaveDrawsAsTheIconAndResetRemoves() async throws {
        let dots = "0" + String(repeating: ".", count: 79) + "2"
        try await call(["draw", "weather"])

        try await call(["drawer", dots])
        let draft = try await view().value("dots")
        try await call(["save"])
        let changes = await app.changeList
        let path = try XCTUnwrap(saved)
        let picture = try String(contentsOfFile: path, encoding: .utf8)
        try await call(["draw", "weather"])
        let reopened = try await view().value("dots")
        try await call(["reset", "weather"])

        XCTAssertEqual(draft, dots)
        XCTAssertEqual(changes.last, .spots(["weather"]))
        XCTAssertTrue(path.hasSuffix(".svg"), path)
        XCTAssertEqual(picture.components(separatedBy: "<rect").count - 1, 2)
        XCTAssertTrue(picture.contains("viewBox=\"-2.25 -2.25 13.5 13.5\""), picture)
        XCTAssertEqual(reopened, dots)
        XCTAssertNil(saved)
        XCTAssertFalse(FileManager.default.fileExists(atPath: path))
    }

    func testResetIconInTheMenuGivesTheSpotItsOwnIconBackWithNoSheet() async throws {
        try await call(["draw", "weather"])
        try await call(["drawer", "0" + String(repeating: ".", count: 80)])
        try await call(["save"])
        let path = try XCTUnwrap(saved)

        try await call(["reset", "weather"])

        let opened = await app.opened
        XCTAssertEqual(opened, ["open openspot/icon"])
        XCTAssertNil(saved)
        XCTAssertFalse(FileManager.default.fileExists(atPath: path))
    }

    func testChooseFileAsksForAPictureThatACopyOfBecomesTheIcon() async throws {
        let picture = root.appendingPathComponent("face.png")
        try Data("png".utf8).write(to: picture)

        try await call(["file", "weather"])
        try await call(["picture", picture.path])

        let opened = await app.opened
        let path = try XCTUnwrap(saved)
        XCTAssertEqual(opened, ["choose openspot/icon"])
        XCTAssertTrue(path.hasSuffix(".png"), path)
        XCTAssertNotEqual(path, picture.path)
        XCTAssertEqual(try String(contentsOfFile: path, encoding: .utf8), "png")
    }

    func testClearEmptiesTheDrawingAndSaveThenKeepsNoIcon() async throws {
        try await call(["draw", "weather"])
        try await call(["drawer", "0" + String(repeating: ".", count: 80)])
        try await call(["save"])
        XCTAssertNotNil(saved)

        try await call(["draw", "weather"])
        try await call(["clear"])
        let cleared = try await view().value("dots")
        try await call(["save"])

        XCTAssertEqual(cleared, empty)
        XCTAssertNil(saved)
    }
}
