import XCTest
@testable import OpenspotCore

final class ListColumnsTests: XCTestCase {
    private static let box = "frame=\n\nbox=orders\nrole=list\ncolumn.id=Order\ncolumn.customer=Customer\ncolumn.status=Status\ncolumn.total=Total\ncolumn.country=Country\nnumbers=total\n"
    private static let row = "\nitem=1\nparent=orders\ntitle=#1 · Alice\ndata.id=#1\ndata.customer=Alice\ndata.status=Paid\ndata.total=$9\ndata.country=Japan\n"

    private func columns(_ keys: String = "") throws -> ListColumns {
        try XCTUnwrap(Frame(text: Self.box + keys + Self.row).listColumns)
    }

    private func widths(of rows: String = row, letter: @escaping (String) -> CGFloat = { CGFloat($0.count) * 10 }) throws -> ColumnWidths {
        var widths = ColumnWidths()
        widths.widen(for: try columns(), items: Frame(text: Self.box + rows).items, measure: letter)
        return widths
    }

    func testAListTakesItsColumnsFromItsBoxInOrder() throws {
        let columns = try columns()
        XCTAssertEqual(columns.all.map(\.key), ["id", "customer", "status", "total", "country"])
        XCTAssertEqual(columns.all.map(\.title), ["Order", "Customer", "Status", "Total", "Country"])
        XCTAssertEqual(columns.amount?.key, "total")
        XCTAssertNil(Frame(text: "frame=\n\nbox=a\nrole=list\n\nitem=b\nparent=a\n").listColumns)
    }

    func testAListInsideAnotherBoxHasNoColumns() {
        XCTAssertNil(Frame(text: "frame=\n\nbox=row\nclass=flex-row\n\nbox=a\nrole=list\nparent=row\ncolumn.id=Order\n\nitem=b\nparent=a\ndata.id=1\n").listColumns)
        XCTAssertNotNil(Frame(text: "frame=\nclass=gap-inner\n\nbox=a\nrole=list\ncolumn.id=Order\n\nitem=b\nparent=a\ndata.id=1\n").listColumns)
    }

    func testAsManyColumnsShowAsInTheBrowser() throws {
        for fit in try Vectors.read().fits {
            let frame = Frame(text: fit.columns == 5 ? Self.box + Self.row : "frame=\n\nbox=a\nrole=list\ncolumn.id=Order\n\nitem=1\nparent=a\ndata.id=1\n")
            let columns = try XCTUnwrap(frame.listColumns)
            var widths = ColumnWidths()
            widths.widen(for: columns, items: frame.items) { CGFloat($0.count) * 10 }
            XCTAssertEqual(widths.table(of: columns, in: fit.width)?.columns.count ?? 0, fit.shown, "\(fit)")
        }
    }

    func testASortTurnsAsInTheBrowser() throws {
        for sort in try Vectors.read().sorts {
            XCTAssertEqual(try columns("sort=\(sort.printed)\n").sorted(by: sort.key, after: sort.asked.map { ListSort(text: $0) }).text, sort.next, "\(sort)")
        }
        XCTAssertNil(try columns().sort)
        XCTAssertFalse(Frame(text: Self.box + "sort=\n" + Self.row).keepsRecent)
        XCTAssertTrue(Frame(text: Self.box + Self.row).keepsRecent)
    }

    func testTheColumnsFillTheWidthOfATable() throws {
        XCTAssertEqual(try XCTUnwrap(widths().table(of: columns(), in: 900)).widths.reduce(0, +), 900 - 2 * SpotTokens.padding - 4 * SpotTokens.tableColumnGap, accuracy: 0.01)
    }

    func testAColumnKeepsItsWidthWhenTheRowsThatNeedItLeave() throws {
        var widths = try widths(of: Self.row.replacingOccurrences(of: "Alice", with: "Bartholomew"))
        let wide = try widths.table(of: columns(), in: 700)
        widths.widen(for: try columns(), items: []) { CGFloat($0.count) * 10 }
        XCTAssertEqual(try widths.table(of: columns(), in: 700), wide)
    }

    func testAColumnIsAsWideAsItsWidestTextThoughALongerOneRepeats() throws {
        let rows = (0..<20).map { "\nitem=\($0)\nparent=orders\ndata.customer=iiiiiiiiiiii\n" }.joined() + "\nitem=w\nparent=orders\ndata.customer=WWWWWWWWWWW\n"
        XCTAssertGreaterThan(try XCTUnwrap(widths(of: rows) { $0.contains("W") ? 180 : 10 }.table(of: columns(), in: 400)).widths[1], 104)
    }

    @MainActor
    func testMoreRowsAreMeasuredAloneAndFromTheFirstWithNewColumns() throws {
        let before = TextWidth.measure
        defer { TextWidth.take(before) }
        nonisolated(unsafe) var measured: [String] = []
        TextWidth.take { text, _ in
            measured.append(text)
            return CGFloat(text.count) * 10
        }
        var list = ItemList(items: [])
        list.take(columns: try columns())
        list.replace(Frame(text: Self.box + Self.row).items)
        XCTAssertTrue(measured.contains("Alice"))
        measured = []

        list.append(Frame(text: Self.box + Self.row.replacingOccurrences(of: "item=1", with: "item=2").replacingOccurrences(of: "Alice", with: "Maria Santos")).items)

        XCTAssertTrue(measured.contains("Maria Santos"))
        XCTAssertFalse(measured.contains("Alice"))
        XCTAssertEqual(list.look(in: 900).table?.columns.count, 5)
        XCTAssertEqual(list.look(in: 200), .plain)
    }

    func testARowFindsItsPlaceInATableByTheRowsOfATable() {
        let list = ItemList(items: ["1", "2"].map { SpotItem(title: $0, run: $0) } + [SpotItem(title: "3", run: "3", section: "Later")])
        let table = ListLook.table(ListTable(columns: [], widths: []))
        XCTAssertEqual(list.scrollingRows.item(at: table.step + 1, in: table)?.run, "2")
        XCTAssertEqual(["1", "2", "3"].map { list.scrollingRows.ends(of: $0).isFirst }, [true, false, true])
        XCTAssertEqual(["1", "2", "3"].map { list.scrollingRows.ends(of: $0).isLast }, [false, true, true])
    }

    func testTheCheckKnowsTheKeysOfAColumnAndNamesOneThatIsNoColumn() throws {
        func faults(_ keys: String) -> [String] {
            FrameCheck(text: Self.box + keys).partFaults
        }
        XCTAssertEqual(faults("sort=-total\n"), [])
        XCTAssertEqual(faults("sort=\n"), [])
        XCTAssertEqual(faults("numbers=price\nsort=age\n").count, 2)
        XCTAssertEqual(SpotCheck.brokenBlocks(in: Self.box + "numbers=id\n"), [])
        XCTAssertFalse(FrameCheck(text: "box=a\nclass=gap-inner\ncolumn.id=Order\n\ntext=t\nparent=a\n").partFaults.isEmpty)
    }

    private struct Vectors: Decodable {
        let sorts: [Sort]
        let fits: [Fit]

        struct Sort: Decodable {
            let key: String
            let printed: String
            let asked: String?
            let next: String
        }

        struct Fit: Decodable {
            let columns: Int
            let width: CGFloat
            let shown: Int
        }

        static func read() throws -> Vectors {
            try JSONDecoder().decode(Vectors.self, from: Data(contentsOf: Repo.root.appendingPathComponent("app/Tests/Vectors/tables.json")))
        }
    }
}
