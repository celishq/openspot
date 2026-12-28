import XCTest
@testable import OpenspotCore

@MainActor
final class FieldPeekTests: PanelCase {
    private let peekKey = ActionKey(name: "p", isCommand: true)
    private let peek = "box=pa\nrole=peek\nparent=note\n\ntext=words\nparent=pa\nvariant=markdown\nvalue="

    private func page(_ words: String, holdsPeek: Bool = true) -> String {
        "frame=\nclass=gap-inner\n\nfield=note\nvariant=multiline\nvalue=\(words)\n" + (holdsPeek ? "\n\(peek)\(words)\n" : "")
    }

    private func open(_ page: String) async throws {
        try script("note", toml: "title = 'Note'\n\n\(TestSpot.sheet)", "cat <<'EOF'\n\(page)EOF")
        await model.reload()
        model.press("note")
        try await wait("the open sheet") { self.model.openParts?.selectedPart?.id == "note" }
    }

    private var shown: String? {
        guard case .blocks(let tree) = model.peekPane.peek?.look else { return nil }
        return tree.node("words")?.value
    }

    func testAFieldTakesAPeekWithNoFault() {
        XCTAssertEqual(FrameCheck(text: page("# A")).partFaults, [])
        XCTAssertEqual(FrameCheck(text: page("# A")).output.errors, [])
    }

    func testTheCaretOfAFieldTakesALineOfAMultilineTextAlone() {
        let faults = { (keys: String) in FrameCheck(text: "frame=\nclass=gap-inner\n\nfield=note\nvalue=a\n\(keys)\n").partFaults.count }

        XCTAssertEqual(faults("variant=multiline\ncaret=2"), 0)
        XCTAssertEqual(faults("variant=multiline\ncaret=end"), 1)
        XCTAssertEqual(faults("caret=2"), 1)
        XCTAssertEqual([1, 2, 3, 9].map { "a\n\nb"[..<SpotPart.end(ofLine: $0, in: "a\n\nb")] }, ["a", "a\n", "a\n\nb", "a\n\nb"])
    }

    func testCommandPOpensThePeekOfTheFieldPeopleTypeInAndClosesItAgain() async throws {
        try await open(page("# One"))
        XCTAssertTrue(model.hint.text.contains("⌘P Peek"), model.hint.text)

        XCTAssertTrue(model.handlePanelKey(peekKey))

        XCTAssertEqual(shown, "# One")
        XCTAssertEqual(model.peekPane.peek?.title, "")
        XCTAssertEqual(model.openParts?.selectedPart?.id, "note")
        XCTAssertTrue(model.hint.text.contains("⌘P Close Peek"), model.hint.text)
        XCTAssertTrue(model.handlePanelKey(peekKey))
        XCTAssertFalse(model.peekPane.isPeeking)
    }

    func testEscapeClosesThePeekOfAFieldFirst() async throws {
        try await open(page("# One"))
        _ = model.handlePanelKey(peekKey)

        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "escape")))

        XCTAssertFalse(model.peekPane.isPeeking)
        XCTAssertEqual(model.openSheetID, "note")
    }

    func testThePeekFollowsTheNextFrameAndKeepsItsPlace() async throws {
        try await open(page("# One"))
        model.followHint()
        _ = model.handlePanelKey(peekKey)
        model.peekPane.measure(beyond: 100)
        model.scrollPeek(by: 40)

        await model.openSheet?.take(page("# Two"), Frame(text: page("# Two")))

        try await wait("the peek of the next frame") { self.shown == "# Two" }
        XCTAssertEqual(model.peekPane.scroll, 40)
    }

    func testThePageKeysStayWithTheTextPeopleTypeIn() async throws {
        try await open(page("# One"))
        _ = model.handlePanelKey(peekKey)
        model.peekPane.measure(beyond: 100)

        XCTAssertFalse(model.handlePanelKey(ActionKey(name: "pagedown")))
        XCTAssertEqual(model.peekPane.scroll, 0)
    }

    func testAFieldWithNoPeekLeavesCommandPAlone() async throws {
        try await open(page("# One", holdsPeek: false))

        XCTAssertFalse(model.handlePanelKey(peekKey))
        XCTAssertFalse(model.hint.text.contains("Peek"), model.hint.text)
    }
}
