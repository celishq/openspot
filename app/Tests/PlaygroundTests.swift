import XCTest
@testable import OpenspotCore

@MainActor
final class PlaygroundTests: XCTestCase {
    private static let guide = """
    # Blocks

    ## Each kind owns its keys

    | Key      | Is                          |
    | -------- | --------------------------- |
    | `parent` | The id of the block it sits in. |

    | Kind                 | Is                                       |
    | -------------------- | ---------------------------------------- |
    | [`item`](#items)     | A row. A press runs `press`.             |
    | [`text`](#text)      | Words.                                   |
    | [A view](#views)     | A block your SwiftUI file draws.         |

    ## Items

    | Key             | Is                       |
    | --------------- | ------------------------ |
    | `title`         | The first line of the row. |
    | `url`, `text`   | The value the row stands for. |

    ```ini
    frame=

    item=a
    title=A
    ```

    ## Text

    | Key          | Is         |
    | ------------ | ---------- |
    | `value`      | The words. |

    ```ini
    frame=
    class=gap-inner

    text=a
    value=A
    ```

    ## Views

    ```ini
    frame=
    ```
    """

    private func playground(in folder: URL? = nil, guide: String = PlaygroundTests.guide) throws -> Playground {
        let file = try temporaryFolder().appendingPathComponent("DOCS.md")
        try guide.write(to: file, atomically: true, encoding: .utf8)
        let examples = try temporaryFolder()
        try "frame=\n\nitem=b\n".write(to: examples.appendingPathComponent("b list.frame"), atomically: true, encoding: .utf8)
        try "frame=\n\nitem=a\n".write(to: examples.appendingPathComponent("a list.frame"), atomically: true, encoding: .utf8)
        let playground = Playground(guide: file, examples: examples, frames: PlaygroundFrames(folder: try folder ?? temporaryFolder()))
        playground.read()
        return playground
    }

    func testTheBlocksAreEachKindOfTheReferenceWithWhatItIsAndItsFrame() throws {
        let blocks = try playground().blocks

        XCTAssertEqual(blocks.map(\.title), ["item", "text"])
        XCTAssertEqual(blocks.map(\.place.place), ["block/item", "block/text"])
        XCTAssertEqual(blocks.first?.detail, "A row. A press runs press.")
        XCTAssertEqual(blocks.first?.keys, "title, url, text")
        XCTAssertEqual(blocks.last?.text, "frame=\nclass=gap-inner\n\ntext=a\nvalue=A\n")
    }

    func testTheExamplesFollowTheBlocks() throws {
        let playground = try playground()

        XCTAssertEqual(playground.examples.map(\.title), ["a list", "b list"])
        XCTAssertEqual(playground.examples.first?.place.place, "example/a list")
        XCTAssertEqual(playground.page.place.place, "block/item")
    }

    func testEachKindOfTheReferenceHasAFrameWithNoFaults() throws {
        let blocks = try playground(guide: try RepoDoc("docs/reference/blocks.md").text).blocks

        XCTAssertEqual(blocks.first { $0.title == "text" }?.keys, "value, variant, until, color, selectable")
        XCTAssertEqual(blocks.first { $0.title == "box" }?.keys, "role, title, loading, detail, recents, hotkeys, peek, reorder, select, new, column.<key>, numbers, sort, pin, selectable, action")

        XCTAssertEqual(blocks.map(\.title), ["box", "item", "text", "number", "picture", "button", "field", "option"])
        for block in blocks {
            XCTAssertFalse(block.text.isEmpty, block.title)
            XCTAssertEqual(FrameCheck(text: block.text).sheetFaults, [], block.title)
        }
    }

    func testEachShippedExampleHasNoFaults() {
        let examples = PlaygroundFrames(folder: Repo.root.appendingPathComponent("app/Frames")).read(as: .example)

        XCTAssertFalse(examples.isEmpty)
        for example in examples {
            XCTAssertEqual(FrameCheck(text: example.text).sheetFaults, [], example.title)
        }
    }

    func testAnEditDrawsTheSheetAndReportsItsFaults() throws {
        let playground = try playground()

        playground.edit("frame=\nclass=gap-inner glow\n\ntext=b\nvalue=B\n")

        XCTAssertEqual(playground.text, "frame=\nclass=gap-inner glow\n\ntext=b\nvalue=B\n")
        XCTAssertEqual(SheetParts(output: playground.output).parts.map(\.id), ["b"])
        XCTAssertEqual(playground.faults, [FrameFault(words: "the root has an unknown class: glow", line: 2)])
    }

    func testBackReturnsToThePageLeftWithItsEdit() throws {
        let playground = try playground()
        playground.edit("frame=\n\nitem=z\n")

        playground.go(PlaygroundPlace(.block, "text"))
        playground.goBack()

        XCTAssertEqual(playground.page.place.place, "block/item")
        XCTAssertEqual(playground.text, "frame=\n\nitem=z\n")
        playground.goForward()
        XCTAssertEqual(playground.page.place.place, "block/text")
    }

    func testASearchKeepsThePagesWhoseWordsMatch() throws {
        let playground = try playground()

        playground.search("WORDS")

        XCTAssertEqual(playground.found.map(\.place.place), ["block/text"])
    }

    func testNewMakesAFrameOfYourOwnFromThePageShownAndKeepsIt() throws {
        let folder = try temporaryFolder()
        let playground = try playground(in: folder)
        playground.go(PlaygroundPlace(.block, "text"))

        playground.makeFrame()
        playground.edit("frame=\n\nitem=mine\n")
        playground.makeFrame()

        XCTAssertEqual(playground.mine.map(\.title), ["Frame 1", "Frame 2"])
        XCTAssertEqual(playground.page.place.place, "mine/Frame 2")
        XCTAssertEqual(playground.text, "frame=\n\nitem=mine\n")
        let again = try self.playground(in: folder)
        XCTAssertEqual(again.mine.map(\.text), ["frame=\n\nitem=mine\n", "frame=\n\nitem=mine\n"])
    }

    func testRemoveDropsYourFrameFromTheDiskAndTheTrail() throws {
        let folder = try temporaryFolder()
        let playground = try playground(in: folder)
        playground.makeFrame()

        playground.remove(PlaygroundPlace(.mine, "Frame 1"))

        XCTAssertEqual(playground.mine, [])
        XCTAssertEqual(playground.page.place.place, "block/item")
        XCTAssertFalse(playground.trail.back.contains { $0.value == PlaygroundPlace(.mine, "Frame 1") })
        XCTAssertEqual(try self.playground(in: folder).mine, [])
    }

    func testOpenLandsOnAKnownPageOnly() throws {
        let playground = try playground()

        XCTAssertTrue(playground.open(at: PlaygroundPlace(.block, "text")))
        XCTAssertFalse(playground.open(at: PlaygroundPlace(.block, "glow")))
        XCTAssertEqual(playground.page.place.place, "block/text")
        XCTAssertTrue(playground.trail.back.isEmpty)
    }

    func testAPlaceReadsItsKindAndNameAndPrintsThemBack() {
        XCTAssertEqual(PlaygroundPlace(place: "example/text in, text out"), PlaygroundPlace(.example, "text in, text out"))
        XCTAssertEqual(PlaygroundPlace(.mine, "Frame 1").place, "mine/Frame 1")
        XCTAssertNil(PlaygroundPlace(place: "gone"))
        XCTAssertNil(PlaygroundPlace(place: "glow/text"))
    }

    func testFaultsComeInTheOrderOfTheirLines() throws {
        let playground = try playground()

        playground.edit("frame=\nclass=gap-inner glow\n\ntext=song\nvalue=A\nshade=dark\n")

        XCTAssertEqual(playground.faults.map(\.line), [2, 6])
    }
}
