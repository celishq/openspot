import XCTest
@testable import OpenspotCore

@MainActor
final class PeekBlocksTests: PanelCase {
    private let peekKey = ActionKey(name: "p", isCommand: true)

    func testAPeekBlockAndItsChildrenBelongToTheirRowAndAreNoPartOfTheSheet() {
        let frame = Frame(text: "item=a\ntitle=A\n\nbox=pa\nrole=peek\nparent=a\n\ntext=big\nparent=pa\nvalue=Big\n\nitem=b\ntitle=B\n")

        XCTAssertEqual(frame.errors, [])
        XCTAssertEqual(frame.items.map(\.title), ["A", "B"])
        XCTAssertEqual(frame.items.first?.peek.map(\.firstLine), ["box=pa", "text=big"])
        XCTAssertEqual(frame.items.last?.peek, [])
    }

    func testARowThatCarriesAPeekShowsItsBlocksWithNoRunOfTheSpot() async throws {
        try script("history", toml: "title = 'History'\n\n\(TestSpot.sheet)", "printf 'item=a\\ntitle=Red\\ntext=#ff0000\\n\\nbox=pa\\nrole=peek\\nparent=a\\n\\ntext=hex\\nparent=pa\\nvalue=#FF0000\\n\\nnumber=red\\nparent=pa\\ntitle=Red\\nvalue=255\\n'")
        await model.reload()
        model.press("history")
        try await wait("the open list") { self.model.openSheet?.list.shown.isEmpty == false }

        XCTAssertTrue(model.handleKey(peekKey))

        guard case .blocks(let tree) = model.peekPane.peek?.look else { return XCTFail("no blocks: \(String(describing: model.peekPane.peek?.look))") }
        XCTAssertEqual(tree.node("hex")?.block.value("value"), "#FF0000")
        XCTAssertEqual(tree.node("red")?.kind, .number)
    }

    func testAPeekOfBlocksScrollsWithinItsMeasuredHeightAndKeepsItsPlaceWhenItsItemChanges() async throws {
        let rows = { (words: String) in "item=a\ntitle=A\n\nbox=pa\nrole=peek\nparent=a\n\ntext=t\nparent=pa\nvariant=markdown\nvalue=\(words)\n\nitem=b\ntitle=B\n\nbox=pb\nrole=peek\nparent=b\n\ntext=u\nparent=pb\nvalue=B\n" }
        try script("history", toml: "title = 'History'\n\n\(TestSpot.sheet)", "cat <<'EOF'\n\(rows("# One"))EOF")
        await model.reload()
        model.press("history")
        try await wait("the open list") { self.model.openSheet?.list.shown.isEmpty == false }
        XCTAssertTrue(model.handleKey(peekKey))

        model.peekPane.measure(beyond: 100)
        model.scrollPeek(by: 60)
        await model.openSheet?.take(rows("# Two"), Frame(text: rows("# Two")))
        model.takePeek()

        XCTAssertEqual(model.peekPane.scroll, 60)
        guard case .blocks(let tree) = model.peekPane.peek?.look else { return XCTFail("no blocks") }
        XCTAssertEqual(tree.node("t")?.value, "# Two")
        model.peekPane.measure(beyond: 20)
        XCTAssertEqual(model.peekPane.scroll, 20)
        _ = model.handleSearchKey(ActionKey(name: "down"))
        XCTAssertEqual(model.peekPane.scroll, 0)
    }

    func testAPeekOfOnlyUnknownBlocksFallsBackToTheRowsValue() {
        let frame = Frame(text: "item=a\ntitle=A\ntext=words\n\nbox=pa\nrole=peek\nparent=a\n\nslider=s\nparent=pa\n")

        XCTAssertEqual(frame.items.first.flatMap { Peek(item: $0) }?.look, .text("words"))
    }

    func testAPeekWhoseParentNamesNoRowIsAFaultOfTheFrame() {
        let frame = Frame(text: "item=a\ntitle=A\n\nbox=pa\nrole=peek\nparent=z\n")

        XCTAssertEqual(frame.errors, ["box=pa"])
    }
}
