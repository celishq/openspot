import XCTest

final class NoteTests: XCTestCase {
    private func note(_ words: String...) -> Note {
        Note(made: Date(timeIntervalSince1970: 1_798_000_000), lines: words.map { Line(text: $0) } + [Line()])
    }

    func testItsDateNamesItInTheLanguageOfThePerson() {
        XCTAssertTrue(note().date(in: Locale(identifier: "uk")).hasSuffix("грудня"))
        XCTAssertTrue(note().date(in: Locale(identifier: "en_GB")).hasSuffix("December"))
        XCTAssertEqual(note().date(in: Locale(identifier: "uk")).first?.isUppercase, true)
    }

    func testASheetKeepsTheDateItWasMadeOnAfterItIsSavedAndRead() throws {
        let folder = URL(fileURLWithPath: try XCTUnwrap(ProcessInfo.processInfo.environment["TO_DO_LIST_TESTS"])).appendingPathComponent(UUID().uuidString)
        let file = folder.appendingPathComponent("sheets.json")
        let old = Note(made: Date(timeIntervalSinceNow: -40 * 86400), lines: [Line(text: "Milk")])
        try Pile(notes: [old]).save(to: file)

        let read = try XCTUnwrap(Pile.read(file).notes.first)

        XCTAssertEqual(read.date(), old.date())
        XCTAssertNotEqual(read.date(), Note(made: Date()).date())
    }

    func testWritingOnTheLastLineLeavesABlankOneAfterIt() {
        var note = note()
        XCTAssertNil(note.write("Milk", in: note.lines[0].id))
        XCTAssertEqual(note.lines.map(\.text), ["Milk", ""])
    }

    func testPastedLinesBecomeLinesAndTheLastTakesTheCaret() {
        var note = note("Milk")
        let next = note.write("Milk\n\n  Bread\nTea", in: note.lines[0].id)
        XCTAssertEqual(note.lines.map(\.text), ["Milk", "Bread", "Tea", ""])
        XCTAssertEqual(next, note.lines[2].id)
    }

    func testReturnOpensOneBlankLineAndNoSecondOne() {
        var note = note("Milk", "Bread")
        let next = note.next(after: note.lines[0].id)
        XCTAssertEqual(note.lines.map(\.text), ["Milk", "", "Bread", ""])
        XCTAssertEqual(next, note.lines[1].id)
        XCTAssertEqual(note.next(after: note.lines[0].id), next)
        XCTAssertNil(note.next(after: note.lines[1].id))
    }

    func testRemovingALineGivesTheOpenOneBeforeIt() {
        var note = note("Milk", "Bread", "Tea")
        note.tick(note.lines[1].id)
        XCTAssertEqual(note.remove(note.lines[2].id), note.lines[0].id)
        XCTAssertEqual(note.lines.map(\.text), ["Milk", "Bread", ""])
    }

    func testABlankLineTakesNoTickAndLeavesWhenThePersonDoes() {
        var note = note("Milk", " ", "Bread")
        note.tick(note.lines[1].id)
        XCTAssertEqual(note.doneCount, 0)
        note.tidy()
        XCTAssertEqual(note.lines.map(\.text), ["Milk", "Bread", ""])
    }

    func testAPileReadsAsItWasSavedAndAnUnreadableOneIsKeptAside() throws {
        let folder = URL(fileURLWithPath: try XCTUnwrap(ProcessInfo.processInfo.environment["TO_DO_LIST_TESTS"])).appendingPathComponent(UUID().uuidString)
        let file = folder.appendingPathComponent("sheets.json")
        XCTAssertEqual(Pile.read(file), Pile())
        let pile = Pile(notes: [note("Milk")])
        try pile.save(to: file)
        XCTAssertEqual(Pile.read(file), pile)
        try Data("{".utf8).write(to: file)
        XCTAssertEqual(Pile.read(file), Pile())
        XCTAssertEqual(try String(contentsOf: folder.appendingPathComponent("sheets.unread.json"), encoding: .utf8), "{")
    }

    func testSheetsFillTheScreenFromTheTopRightWithNoOverlap() {
        let screen = CGRect(x: 0, y: 0, width: 1000, height: 800), size = CGSize(width: 260, height: 300)
        var taken: [CGRect] = []
        for _ in 0..<6 {
            let corner = Spread.place(for: size, on: screen, beside: taken)
            let paper = CGRect(x: corner.x, y: corner.y - size.height, width: size.width, height: size.height)
            XCTAssertTrue(screen.contains(paper))
            XCTAssertFalse(taken.contains { $0.intersects(paper) })
            taken.append(paper)
        }
        XCTAssertEqual(taken[0].maxX, 976)
    }

    func testASheetOfALostScreenComesBackOntoOne() {
        let screen = CGRect(x: 0, y: 0, width: 1000, height: 800), size = CGSize(width: 260, height: 300)
        XCTAssertEqual(Spread.kept(CGPoint(x: 2000, y: 500), size: size, on: [screen]), CGPoint(x: 740, y: 500))
        XCTAssertEqual(Spread.kept(CGPoint(x: 100, y: 500), size: size, on: [screen]), CGPoint(x: 100, y: 500))
    }

    func testOnlyTheTickThatFinishesTheListSaysSo() {
        var note = note("Milk", "Bread")
        XCTAssertFalse(note.tick(note.lines[0].id))
        XCTAssertTrue(note.tick(note.lines[1].id))
        XCTAssertFalse(note.tick(note.lines[1].id))
    }

    func testALongListTakesANewColumnAndNoLineLiesPastTheHeight() {
        let places = Columns.places(of: Array(repeating: 24, count: 50), width: 200, gap: 20, tallest: 500)
        XCTAssertEqual(places.size, CGSize(width: 640, height: 480))
        XCTAssertEqual(places.corners[20], CGPoint(x: 220, y: 0))
        XCTAssertEqual(Columns.places(of: [24, 24], width: 200, gap: 20, tallest: 500).size, CGSize(width: 200, height: 48))
    }
}
