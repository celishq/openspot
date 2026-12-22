import XCTest

final class NoteTests: XCTestCase {
    private func sheet(_ words: String...) -> Sheet {
        Sheet(made: Date(timeIntervalSince1970: 1_798_000_000), todos: words.map { Todo(text: $0) } + [Todo()])
    }

    func testItsDateNamesItInTheLanguageOfThePerson() {
        XCTAssertTrue(sheet().date(in: Locale(identifier: "uk")).hasSuffix("грудня"))
        XCTAssertTrue(sheet().date(in: Locale(identifier: "en_GB")).hasSuffix("December"))
        XCTAssertEqual(sheet().date(in: Locale(identifier: "uk")).first?.isUppercase, true)
    }

    func testASheetKeepsTheDateItWasMadeOnAfterItIsSavedAndRead() throws {
        let folder = URL(fileURLWithPath: try XCTUnwrap(ProcessInfo.processInfo.environment["TO_DO_LIST_TESTS"])).appendingPathComponent(UUID().uuidString)
        let file = folder.appendingPathComponent("sheets.json")
        let old = Sheet(made: Date(timeIntervalSinceNow: -40 * 86400), todos: [Todo(text: "Milk")])
        try Sheets(all: [old]).save(to: file)

        let read = try XCTUnwrap(Sheets.read(file).all.first)

        XCTAssertEqual(read.date(), old.date())
        XCTAssertNotEqual(read.date(), Sheet(made: Date()).date())
    }

    func testWritingOnTheLastLineLeavesABlankOneAfterIt() {
        var sheet = sheet()
        XCTAssertNil(sheet.write("Milk", in: sheet.todos[0].id))
        XCTAssertEqual(sheet.todos.map(\.text), ["Milk", ""])
    }

    func testPastedLinesBecomeLinesAndTheLastTakesTheCaret() {
        var sheet = sheet("Milk")
        let next = sheet.write("Milk\n\n  Bread\nTea", in: sheet.todos[0].id)
        XCTAssertEqual(sheet.todos.map(\.text), ["Milk", "Bread", "Tea", ""])
        XCTAssertEqual(next, sheet.todos[2].id)
    }

    func testReturnOpensOneBlankLineAndNoSecondOne() {
        var sheet = sheet("Milk", "Bread")
        let next = sheet.next(after: sheet.todos[0].id)
        XCTAssertEqual(sheet.todos.map(\.text), ["Milk", "", "Bread", ""])
        XCTAssertEqual(next, sheet.todos[1].id)
        XCTAssertEqual(sheet.next(after: sheet.todos[0].id), next)
        XCTAssertNil(sheet.next(after: sheet.todos[1].id))
    }

    func testRemovingALineGivesTheOpenOneBeforeIt() {
        var sheet = sheet("Milk", "Bread", "Tea")
        sheet.tick(sheet.todos[1].id)
        XCTAssertEqual(sheet.remove(sheet.todos[2].id), sheet.todos[0].id)
        XCTAssertEqual(sheet.todos.map(\.text), ["Milk", "Bread", ""])
    }

    func testABlankLineTakesNoTickAndLeavesWhenThePersonDoes() {
        var sheet = sheet("Milk", " ", "Bread")
        sheet.tick(sheet.todos[1].id)
        XCTAssertEqual(sheet.doneCount, 0)
        sheet.tidy()
        XCTAssertEqual(sheet.todos.map(\.text), ["Milk", "Bread", ""])
    }

    func testAPileReadsAsItWasSavedAndAnUnreadableOneIsKeptAside() throws {
        let folder = URL(fileURLWithPath: try XCTUnwrap(ProcessInfo.processInfo.environment["TO_DO_LIST_TESTS"])).appendingPathComponent(UUID().uuidString)
        let file = folder.appendingPathComponent("sheets.json")
        XCTAssertEqual(Sheets.read(file), Sheets())
        let sheets = Sheets(all: [sheet("Milk")])
        try sheets.save(to: file)
        XCTAssertEqual(Sheets.read(file), sheets)
        try Data("{".utf8).write(to: file)
        XCTAssertEqual(Sheets.read(file), Sheets())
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
        var sheet = sheet("Milk", "Bread")
        XCTAssertFalse(sheet.tick(sheet.todos[0].id))
        XCTAssertTrue(sheet.tick(sheet.todos[1].id))
        XCTAssertFalse(sheet.tick(sheet.todos[1].id))
    }

    func testALongListTakesANewColumnAndNoLineLiesPastTheHeight() {
        let places = Columns.places(of: Array(repeating: 24, count: 50), width: 200, gap: 20, tallest: 500)
        XCTAssertEqual(places.size, CGSize(width: 640, height: 480))
        XCTAssertEqual(places.corners[20], CGPoint(x: 220, y: 0))
        XCTAssertEqual(Columns.places(of: [24, 24], width: 200, gap: 20, tallest: 500).size, CGSize(width: 200, height: 48))
    }

    func testASheetThatGrowsPastTheFootOrTheSideOfItsScreenMovesBackOntoIt() {
        let screen = CGRect(x: 0, y: 0, width: 1000, height: 800), old = CGRect(x: 700, y: 50, width: 260, height: 200)
        XCTAssertEqual(Spread.grown(CGRect(x: 700, y: -50, width: 260, height: 300), from: old, in: screen).minY, 0)
        XCTAssertEqual(Spread.grown(CGRect(x: 700, y: 50, width: 520, height: 200), from: old, in: screen).maxX, 1000)
        XCTAssertEqual(Spread.grown(old.offsetBy(dx: 0, dy: -80), from: old, in: screen).minY, -30)
    }

    func testSheetsKeptByTheFirstVersionStillRead() throws {
        let kept = #"{"notes":[{"id":"7F793C09-09F2-46B7-BB70-59A628B6894A","title":"","made":803000000,"place":[1440,1060],"lines":[{"id":"E0ED305A-BD5E-4E28-9A7D-AF1A48277494","text":"Milk","done":true}]}]}"#
        let sheet = try XCTUnwrap(JSONDecoder().decode(Sheets.self, from: Data(kept.utf8)).all.first)
        XCTAssertEqual(sheet.todos.map(\.text), ["Milk"])
        XCTAssertEqual(sheet.place, CGPoint(x: 1440, y: 1060))
        XCTAssertEqual(try JSONSerialization.jsonObject(with: JSONEncoder().encode(Sheets(all: [sheet]))) as? NSDictionary, try JSONSerialization.jsonObject(with: Data(kept.utf8)) as? NSDictionary)
    }
}
