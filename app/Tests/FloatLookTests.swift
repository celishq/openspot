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

    private var window: CGSize {
        model.floatWindow(of: "note")
    }

    func testAFloatOfATextStartsAtTheSizeItsSpotAsksForAndKeepsTheOneOfThePerson() async throws {
        try await note(toml: "float-size = '560x600'")
        XCTAssertEqual(window, CGSize(width: 560, height: 600))

        model.resizeFloat("note", to: CGSize(width: 700, height: 500))
        model.land("note")
        XCTAssertEqual(files.floatLook(of: "note")?.size, CGSize(width: 700, height: 500))

        model.floatLooks = [:]
        model.float("note")
        try await wait("the float again") { self.window == CGSize(width: 700, height: 500) }
        model.resizeFloat("note", to: .zero)
        XCTAssertEqual(window, SpotTokens.floatMinSize)
    }

    private var files: AppPlaces {
        model.files
    }

    func testCommandPShowsThePeekInAWiderFloatAndTakesTheWidthBack() async throws {
        try await note()
        let narrow = window

        XCTAssertTrue(model.handleFloatKey(ActionKey(name: "p", isCommand: true), in: "note"))
        XCTAssertEqual(window, CGSize(width: narrow.width + SpotTokens.peekWidth, height: narrow.height))
        guard case .blocks(let tree)? = model.floatPeek(of: "note")?.look else { return XCTFail("No peek") }
        XCTAssertEqual(tree.node("words")?.value, "# One")

        model.resizeFloat("note", to: CGSize(width: 900, height: 640))
        XCTAssertTrue(model.togglePeek(of: "note", in: .float))
        XCTAssertEqual(window, CGSize(width: 900 - SpotTokens.peekWidth, height: 640))
        model.togglePeek(of: "note", in: .float)
        XCTAssertEqual(window, CGSize(width: 900, height: 640))
    }

    func testAFloatWithNoLongTextKeepsTheSizeOfItsSheet() async throws {
        try await note(variant: "title=Name")

        XCTAssertNil(model.smallestFloat(of: "note"))
        XCTAssertEqual(window, SpotTokens.sheetRect(parts: model.runsByID["note"]?.panel, top: .bare).size)
    }

    func testAFloatOfAListPeeksAtItsSelectedItem() async throws {
        try script("colors", toml: "title = 'Colors'\n\n\(TestSpot.sheet)", "printf 'item=red\\ntitle=Red\\ntext=The first\\n\\nitem=blue\\ntitle=Blue\\ntext=The next\\n'")
        await model.reload()
        model.float("colors")
        try await wait("the list") { self.model.runsByID["colors"]?.list.shown.count == 2 }
        let narrow = model.floatWindow(of: "colors")

        XCTAssertTrue(model.handleFloatKey(ActionKey(name: "p", isCommand: true), in: "colors"))
        XCTAssertEqual(model.floatPeek(of: "colors")?.title, "Red")
        XCTAssertEqual(model.floatWindow(of: "colors").width, narrow.width + SpotTokens.peekWidth)

        _ = model.handleFloatKey(ActionKey(name: "down"), in: "colors")
        XCTAssertEqual(model.floatPeek(of: "colors")?.title, "Blue")
        XCTAssertFalse(model.peekPane.isPeeking)
    }

    func testOpenInFloatClosesThePanelAndKeepsTheFileOpen() async throws {
        try script("note", toml: "title = 'Note'\n\n\(TestSpot.sheet)", "printf 'frame=\\nclass=gap-inner\\n\\nfield=note\\ntype=file\\nvariant=multiline\\nvalue=%s\\n' \"$OPENSPOT_DATA/a.md\"")
        await model.reload()
        await openPanel()
        model.press("note")
        try await wait("the file") { self.model.runsByID["note"]?.textFiles["note"]?.phase == .ready }
        let file = try XCTUnwrap(model.runsByID["note"]?.textFiles["note"])
        let dismissals = host.dismissals

        XCTAssertTrue(model.openInFloat("note"))

        XCTAssertEqual(host.dismissals, dismissals + 1)
        XCTAssertEqual(host.focusReturns.last, false)
        XCTAssertTrue(model.runs.floating.contains("note"))
        XCTAssertTrue(model.runsByID["note"]?.textFiles["note"] === file)
    }

    func testTheMenuOffersAFloatOnACardAndInItsOpenSheetUntilItFloats() async throws {
        try "#!/bin/sh\n".writeScript(to: core.appendingPathComponent("openspot.spot/place.sh"), toml: "title = 'Place'\n\n[actions.go]\ntitle = 'Open in Float'\noffers = ['actions off-float, over-sheet']\n\n[actions.other]\ntitle = 'Other'\noffers = ['actions']")
        try script("note", toml: "title = 'Note'\n\n\(TestSpot.sheet)", "printf 'frame=\\nclass=gap-inner\\n\\nfield=note\\nvariant=multiline\\nvalue=a\\n'")
        await model.reload()
        await openPanel()
        let entry = try XCTUnwrap(model.entries.first { $0.id == "note" })
        let titles = {
            var answers = HookAnswers()
            return self.model.offered(on: SpotsModel.Target(entry: entry, item: nil), answers: &answers, asks: false).map(\.action.title)
        }
        XCTAssertEqual(titles(), ["Open in Float", "Other"])

        model.press("note")
        try await wait("the sheet") { self.model.openSheetID == "note" }
        XCTAssertEqual(titles(), ["Open in Float"])

        XCTAssertTrue(model.openInFloat("note"))
        XCTAssertFalse(titles().contains("Open in Float"))
        XCTAssertFalse(model.openInFloat("gone"))
    }

    func testAPinStaysWithItsSpotBesideItsSizeAndPeek() async throws {
        try await note()
        XCTAssertFalse(model.isPinned(float: "note"))
        model.resizeFloat("note", to: CGSize(width: 700, height: 500))
        model.togglePin(ofFloat: "note")
        XCTAssertEqual(files.floatLook(of: "note"), FloatLook(size: CGSize(width: 700, height: 500), isPinned: true))

        model.land("note")
        model.floatLooks = [:]
        model.float("note")
        XCTAssertTrue(model.isPinned(float: "note"))
        model.togglePin(ofFloat: "note")
        XCTAssertFalse(model.isPinned(float: "note"))
    }

    func testAShortcutBringsAFloatBehindOtherWindowsForwardAndClosesTheOneInFront() async throws {
        try await note()

        host.raisesFloats = true
        model.float("note")
        XCTAssertEqual(host.raises, ["note"])
        XCTAssertTrue(model.runs.floating.contains("note"))

        host.raisesFloats = false
        model.float("note")
        XCTAssertFalse(model.runs.floating.contains("note"))
    }

    func testASheetFloatsInAWindowUnlessItIsPassing() async throws {
        try await note()
        XCTAssertEqual(model.runs.floats["note"], .window)
        model.land("note")

        host.isMouseDown = true
        model.float("note")
        XCTAssertEqual(model.runs.floats["note"], .pointer)
        model.land("note")
        host.isMouseDown = false

        model.float("note", fromMenuBar: true)
        XCTAssertEqual(model.runs.floats["note"], .menuItem)
        model.land("note")

        try await note(toml: "float-at = 'text-cursor'")
        XCTAssertEqual(model.runs.floats["note"], .textCursor)
    }

    func testAFloatSizeIsAWidthAndAHeight() {
        XCTAssertEqual(Manifest.frame(of: "640x480"), CGSize(width: 640, height: 480))
        for wrong in ["640", "640x", "x480", "10x10", "640x480x2", "wide"] { XCTAssertNil(Manifest.frame(of: wrong), wrong) }
    }
}
