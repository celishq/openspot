import XCTest
@testable import OpenspotCore

final class NoteStackTests: XCTestCase {
    private func note(_ title: String) throws -> PanelNote {
        try PanelNote(frame: "frame=\ntitle=\(title)\n\nbutton=ok\ntitle=OK\n", sender: nil, lasts: 600, at: Date(timeIntervalSince1970: 1000))
    }

    private func stack(_ titles: [String]) throws -> NoteStack {
        var stack = NoteStack()
        for title in titles { XCTAssertTrue(stack.add(try note(title))) }
        return stack
    }

    func testANewNoteJoinsAtTheEndAndTheOldestKeepsShowing() throws {
        let stack = try stack(["a", "b", "c"])

        XCTAssertEqual(stack.notes.map(\.title), ["a", "b", "c"])
        XCTAssertEqual(stack.shown?.title, "a")
    }

    private func news(_ title: String) throws -> PanelNote {
        try PanelNote(frame: "frame=\ntitle=\(title)\n", sender: nil, lasts: nil, at: Date(timeIntervalSince1970: 1000))
    }

    func testANoteThatWaitsForAnAnswerGoesBeforeNewsAndTheShownOneStays() throws {
        var stack = NoteStack()
        for note in [try news("a"), try news("b"), try note("c"), try note("d")] { XCTAssertTrue(stack.add(note)) }

        XCTAssertEqual(stack.notes.map(\.title), ["c", "d", "a", "b"])
        XCTAssertEqual(stack.shown?.title, "a")
        stack.rewind()
        XCTAssertEqual(stack.shown?.title, "c")
    }

    func testAFullStackDropsItsOldestNewsForANoteThatWaitsAndForNothingElse() throws {
        var stack = try stack((2...NoteStack.limit).map(String.init))
        XCTAssertTrue(stack.add(try news("old")))

        XCTAssertFalse(stack.add(try news("new")))
        XCTAssertTrue(stack.add(try note("ask")))

        XCTAssertEqual(stack.notes.count, NoteStack.limit)
        XCTAssertEqual(stack.notes.last?.title, "ask")
    }

    func testAStepStopsAtEachEnd() throws {
        var stack = try stack(["a", "b"])

        stack.step(by: -1)
        XCTAssertEqual(stack.shown?.title, "a")
        stack.step(by: 1)
        stack.step(by: 1)
        XCTAssertEqual(stack.shown?.title, "b")
    }

    func testTheNextNoteShowsWhenTheShownOneLeavesAndTheOneBeforeWhenItWasTheLast() throws {
        var stack = try stack(["a", "b", "c"])
        stack.step(by: 1)

        stack.remove([stack.notes[1].id])
        XCTAssertEqual(stack.shown?.title, "c")
        stack.remove([stack.notes[1].id])
        XCTAssertEqual(stack.shown?.title, "a")
        stack.remove([stack.notes[0].id])
        XCTAssertNil(stack.shown)
    }

    func testTheShownNoteStaysWhenAnotherOneLeaves() throws {
        var stack = try stack(["a", "b", "c"])
        stack.show(stack.notes[2].id)

        stack.remove([stack.notes[0].id])

        XCTAssertEqual(stack.shown?.title, "c")
    }

    func testAFullStackTakesNoMore() throws {
        var stack = try stack((1...NoteStack.limit).map(String.init))

        XCTAssertFalse(stack.add(try note("more")))
        XCTAssertEqual(stack.notes.count, NoteStack.limit)
    }
}
