import XCTest
@testable import OpenspotCore

@MainActor
final class FloatLookTests: PanelCase {
    private func note(toml: String = "", variant: String = "variant=multiline") async throws {
        try script("note", toml: "title = 'Note'\n\(toml)\n\n\(TestSpot.sheet)", "printf 'frame=\\nclass=gap-inner\\n\\nfield=note\\n\(variant)\\nvalue=a\\n\\nbox=look\\nrole=peek\\nparent=note\\n\\ntext=words\\nparent=look\\nvariant=markdown\\nvalue=# One\\n'")
        await model.reload()
        model.float("note")
        try await wait("the float") { self.model.runsByID["note"]?.panel?.holdsParts == true }
    }

    private var look: FloatLook? {
        model.floatLook(of: "note")
    }

    func testAFloatOfATextStartsAtTheSizeItsSpotAsksForAndKeepsTheOneOfThePerson() async throws {
        try await note(toml: "float-size = '560x600'")
        XCTAssertEqual(look?.window, CGSize(width: 560, height: 600))

        model.resizeFloat("note", to: CGSize(width: 700, height: 500))
        model.land("note")
        XCTAssertEqual(files.floatLook(of: "note")?.window, CGSize(width: 700, height: 500))

        model.floatLooks = [:]
        model.float("note")
        try await wait("the float again") { self.look?.window == CGSize(width: 700, height: 500) }
        model.resizeFloat("note", to: .zero)
        XCTAssertEqual(look?.window, SpotTokens.floatMinSize)
    }

    private var files: AppPlaces {
        model.files
    }

    func testCommandPShowsThePeekInAWiderFloatAndTakesTheWidthBack() async throws {
        try await note()
        let narrow = try XCTUnwrap(look?.window)

        XCTAssertTrue(model.handleFloatKey(ActionKey(name: "p", isCommand: true), in: "note"))
        XCTAssertEqual(look?.window, CGSize(width: SpotTokens.floatWidthWithPeek, height: narrow.height))
        guard case .blocks(let tree)? = model.floatPeek(of: "note")?.look else { return XCTFail("No peek") }
        XCTAssertEqual(tree.node("words")?.value, "# One")

        model.resizeFloat("note", to: CGSize(width: 900, height: 640))
        XCTAssertTrue(model.toggleFloatPeek("note"))
        XCTAssertEqual(look?.window, CGSize(width: narrow.width, height: 640))
        model.toggleFloatPeek("note")
        XCTAssertEqual(look?.window, CGSize(width: 900, height: 640))
    }

    func testAFloatWithNoLongTextKeepsTheSizeOfItsSheet() async throws {
        try await note(variant: "title=Name")

        XCTAssertNil(look)
        XCTAssertFalse(model.toggleFloatPeek("note"))
    }

    func testOpenInFloatClosesThePanelAndKeepsTheFileOpen() async throws {
        try script("note", toml: "title = 'Note'\n\n\(TestSpot.sheet)", "printf 'frame=\\nclass=gap-inner\\n\\nfield=note\\ntype=file\\nvariant=multiline\\nvalue=%s\\n' \"$OPENSPOT_DATA/a.md\"")
        await model.reload()
        await openPanel()
        model.press("note")
        try await wait("the file") { self.model.runsByID["note"]?.textFiles["note"]?.phase == .ready }
        let file = try XCTUnwrap(model.runsByID["note"]?.textFiles["note"])
        let dismissals = host.dismissals

        model.openInFloat("note")

        XCTAssertEqual(host.dismissals, dismissals + 1)
        XCTAssertTrue(model.runs.floating.contains("note"))
        XCTAssertTrue(model.runsByID["note"]?.textFiles["note"] === file)
    }

    func testAFloatSizeIsAWidthAndAHeight() {
        XCTAssertEqual(Manifest.frame(of: "640x480"), CGSize(width: 640, height: 480))
        for wrong in ["640", "640x", "x480", "10x10", "640x480x2", "wide"] { XCTAssertNil(Manifest.frame(of: wrong), wrong) }
    }
}
