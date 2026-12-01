import XCTest
@testable import OpenspotCore

@MainActor
final class PlaygroundTests: XCTestCase {
    private static let guide = """
    # What your script prints

    ## Kinds of block

    | Kind      | Is                                     | Its own keys                                                         |
    | --------- | -------------------------------------- | -------------------------------------------------------------------- |
    | `item`    | A row of the list. A press runs `press`. | See [Items](#what-your-script-prints/items).                       |
    | `text`    | Words.                                 | `value`, the value on a card.                                        |
    | A view    | A block your SwiftUI file draws.       | Any key.                                                             |

    ## A frame of each kind

    ### `item`

    ```ini
    frame=

    item=a
    title=A
    ```

    ### `text`

    ```ini
    frame=
    class=gap-part

    text=a
    title=A
    ```

    ## Keys of every block

    ```ini
    frame=
    ```
    """

    private func playground(in folder: URL? = nil, guide: String = PlaygroundTests.guide) throws -> Playground {
        let file = try temporaryFolder().appendingPathComponent("DOCS.md")
        try guide.write(to: file, atomically: true, encoding: .utf8)
        let playground = Playground(guide: file, frames: PlaygroundFrames(folder: try folder ?? temporaryFolder()))
        playground.read()
        return playground
    }

    func testTheBlocksAreEachKindOfTheReferenceWithWhatItIsAndItsFrame() throws {
        let blocks = try playground().blocks

        XCTAssertEqual(blocks.map(\.title), ["item", "text"])
        XCTAssertEqual(blocks.map(\.place), ["block/item", "block/text"])
        XCTAssertEqual(blocks.first?.detail, "A row of the list. A press runs press. See Items.")
        XCTAssertEqual(blocks.last?.text, "frame=\nclass=gap-part\n\ntext=a\ntitle=A\n")
    }

    func testTheExamplesFollowTheBlocks() throws {
        let playground = try playground()

        XCTAssertEqual(playground.examples.map(\.title), SheetExamples.all.map(\.name))
        XCTAssertEqual(playground.page.place, "block/item")
    }

    func testEachKindOfTheReferenceHasAFrameWithNoFaults() throws {
        let blocks = try playground(guide: try RepoDoc("docs/reference/blocks.md").text).blocks

        XCTAssertEqual(blocks.map(\.title), ["item", "items", "box", "peek", "text", "number", "series", "icon", "picture", "button", "field", "switch", "choice", "option"])
        for block in blocks {
            XCTAssertFalse(block.text.isEmpty, block.title)
            XCTAssertEqual(FrameCheck(text: block.text).sheetFaults, [], block.title)
        }
    }

    func testEachExampleHasNoFaults() {
        for example in SheetExamples.all {
            XCTAssertEqual(FrameCheck(text: example.text).sheetFaults, [], example.name)
        }
    }

    func testAnEditDrawsTheSheetAndReportsItsFaults() throws {
        let playground = try playground()

        playground.edit("frame=\nclass=gap-part glow\n\ntext=b\ntitle=B\n")

        XCTAssertEqual(playground.text, "frame=\nclass=gap-part glow\n\ntext=b\ntitle=B\n")
        XCTAssertEqual(SheetParts(output: playground.output).parts.map(\.id), ["b"])
        XCTAssertEqual(playground.faults, ["the root has an unknown class: glow"])
    }

    func testBackReturnsToThePageLeftWithItsEdit() throws {
        let playground = try playground()
        playground.edit("frame=\n\nitem=z\n")

        playground.go("block/text")
        playground.goBack()

        XCTAssertEqual(playground.page.place, "block/item")
        XCTAssertEqual(playground.text, "frame=\n\nitem=z\n")
        playground.goForward()
        XCTAssertEqual(playground.page.place, "block/text")
    }

    func testASearchKeepsThePagesWhoseWordsMatch() throws {
        let playground = try playground()

        playground.search("WORDS")

        XCTAssertEqual(playground.found.map(\.place), ["block/text"])
    }

    func testNewMakesAFrameOfYourOwnFromThePageShownAndKeepsIt() throws {
        let folder = try temporaryFolder()
        let playground = try playground(in: folder)
        playground.go("block/text")

        playground.makeFrame()
        playground.edit("frame=\n\nitem=mine\n")
        playground.makeFrame()

        XCTAssertEqual(playground.mine.map(\.title), ["Frame 1", "Frame 2"])
        XCTAssertEqual(playground.page.place, "mine/Frame 2")
        XCTAssertEqual(playground.text, "frame=\n\nitem=mine\n")
        let again = try self.playground(in: folder)
        XCTAssertEqual(again.mine.map(\.text), ["frame=\n\nitem=mine\n", "frame=\n\nitem=mine\n"])
    }

    func testRemoveDropsYourFrameFromTheDiskAndTheTrail() throws {
        let folder = try temporaryFolder()
        let playground = try playground(in: folder)
        playground.makeFrame()

        playground.remove("mine/Frame 1")

        XCTAssertEqual(playground.mine, [])
        XCTAssertEqual(playground.page.place, "block/item")
        XCTAssertFalse(playground.trail.back.contains { $0.value == "mine/Frame 1" })
        XCTAssertEqual(try self.playground(in: folder).mine, [])
    }

    func testOpenLandsOnAKnownPageOnly() throws {
        let playground = try playground()

        XCTAssertTrue(playground.open(at: "block/text"))
        XCTAssertFalse(playground.open(at: "block/glow"))
        XCTAssertEqual(playground.page.place, "block/text")
        XCTAssertTrue(playground.trail.back.isEmpty)
    }
}
