import XCTest
@testable import OpenspotCore

final class ListColumnsTests: XCTestCase {
    private static let box = "frame=\n\nbox=orders\nrole=list\ncolumn.id=Order\ncolumn.customer=Customer\ncolumn.status=Status\ncolumn.total=Total\ncolumn.country=Country\nnumbers=total\n"
    private static let row = "\nitem=1\nparent=orders\ntitle=#1 · Alice\ndata.id=#1\ndata.customer=Alice\ndata.status=Paid\ndata.total=$9\ndata.country=Japan\n"

    private func columns(_ keys: String = "", rows: String = row) throws -> ListColumns {
        let frame = Frame(text: Self.box + keys + rows)
        var columns = try XCTUnwrap(frame.listColumns)
        columns.widen(for: frame.items) { CGFloat($0.count) * 10 }
        return columns
    }

    private func width(of letters: [Int]) -> CGFloat {
        letters.reduce(2 * SpotTokens.padding - SpotTokens.tableColumnGap) { $0 + CGFloat($1) * 10 + SpotTokens.columnSlack + SpotTokens.tableColumnGap }
    }

    func testAListTakesItsColumnsFromItsBoxInOrder() throws {
        let columns = try columns()
        XCTAssertEqual(columns.all.map(\.key), ["id", "customer", "status", "total", "country"])
        XCTAssertEqual(columns.all.map(\.title), ["Order", "Customer", "Status", "Total", "Country"])
        XCTAssertEqual(columns.amount?.key, "total")
        XCTAssertNil(Frame(text: "frame=\n\nbox=a\nrole=list\n\nitem=b\nparent=a\n").listColumns)
    }

    func testATableHasTheColumnsThatFitAndNoneWhenFewerThanFourDo() throws {
        let columns = try columns()
        let all = width(of: [5, 8, 6, 5, 7])
        XCTAssertEqual(columns.table(in: all)?.columns.count, 5)
        XCTAssertEqual(columns.table(in: all - 1)?.columns.count, 4)
        XCTAssertNil(columns.table(in: width(of: [5, 8, 6, 5]) - 1))
        XCTAssertEqual(try XCTUnwrap(columns.table(in: 900)).widths.reduce(0, +), 900 - 2 * SpotTokens.padding - 4 * SpotTokens.tableColumnGap, accuracy: 0.01)
    }

    func testAColumnKeepsItsWidthWhenTheRowsThatNeedItLeave() throws {
        var columns = try columns(rows: Self.row.replacingOccurrences(of: "Alice", with: "Bartholomew"))
        let wide = columns.table(in: 700)
        columns.widen(for: []) { CGFloat($0.count) * 10 }
        XCTAssertEqual(columns.table(in: 700), wide)
    }

    func testAColumnIsAsWideAsItsWidestTextThoughALongerOneRepeats() throws {
        let rows = (0..<20).map { "\nitem=\($0)\nparent=orders\ndata.customer=iiiiiiiiiiii\n" }.joined() + "\nitem=w\nparent=orders\ndata.customer=WWWWWWWWWWW\n"
        let frame = Frame(text: Self.box + rows)
        var columns = try XCTUnwrap(frame.listColumns)
        columns.widen(for: frame.items) { $0.contains("W") ? 180 : 10 }
        XCTAssertGreaterThan(try XCTUnwrap(columns.table(in: 400)).widths[1], 104)
    }

    func testASortStartsWithTheLargestNumberOrTheFirstWordThenTurns() throws {
        for (key, sort, next) in [("total", "", "-total"), ("customer", "", "customer"), ("total", "-total", "total"), ("customer", "customer", "-customer"), ("customer", "-total", "customer")] {
            XCTAssertEqual(try columns("sort=\(sort)\n").sorted(by: key).text, next)
        }
        XCTAssertNil(try columns().sort)
        XCTAssertFalse(Frame(text: Self.box + "sort=\n" + Self.row).keepsRecent)
        XCTAssertTrue(Frame(text: Self.box + Self.row).keepsRecent)
    }

    func testARowFindsItsPlaceInATableByTheRowsOfATable() {
        let list = ItemList(items: ["1", "2"].map { SpotItem(title: $0, run: $0) } + [SpotItem(title: "3", run: "3", section: "Later")])
        XCTAssertEqual(list.scrollingRows.item(at: RowSpacing.table.step + 1, spacing: .table)?.run, "2")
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
}
