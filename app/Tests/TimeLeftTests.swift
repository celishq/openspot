@testable import OpenspotCore
import XCTest

final class TimeLeftTests: XCTestCase {
    private let end = Date(timeIntervalSince1970: 1_800_000_000)

    private func text(_ seconds: Double) -> String {
        TimeLeft(end: end).text(at: end.addingTimeInterval(-seconds))
    }

    func testTheTextCountsWholeSecondsDownToZeroAndNoFurther() {
        XCTAssertEqual([222, 221.4, 60, 9, 0.2, 0, -5].map(text), ["3:42", "3:42", "1:00", "0:09", "0:01", "0:00", "0:00"])
        XCTAssertEqual([3600, 5025, 86400].map(text), ["1:00:00", "1:23:45", "24:00:00"])
    }

    func testEachTickChangesTheTextByOneSecondAndTheLastIsTheEnd() {
        let left = TimeLeft(end: end)
        let ticks = Array(sequence(first: end.addingTimeInterval(-3.4)) { left.nextTick(after: $0) })

        XCTAssertEqual(ticks.map(left.text(at:)), ["0:04", "0:03", "0:02", "0:01", "0:00"])
        XCTAssertEqual(ticks.last, end)
    }

    func testOnlyTheLastMinuteIsEnding() {
        let left = TimeLeft(end: end)

        XCTAssertFalse(left.isEnding(at: end.addingTimeInterval(-61)))
        XCTAssertTrue(left.isEnding(at: end.addingTimeInterval(-60)))
    }

    func testATextAndANumberTakeAnEndAndSayWhenItIsNoTime() throws {
        let blocks = TextBlock.blocks(in: "text=a\nuntil=2027-01-15T08:00:00Z\n\nnumber=b\nuntil=2027-01-15T09:00:00+01:00\n\ntext=c\nuntil=soon\n")

        XCTAssertEqual(blocks.map { BlockKind.faults(in: $0).count }, [0, 0, 1])
        XCTAssertEqual(blocks.map(TimeLeft.init(block:)), [TimeLeft(end: end), TimeLeft(end: end), nil])
    }

    func testANumberWithAVariantTakesNoEnd() {
        let block = TextBlock.blocks(in: "number=b\nvariant=ring\nvalue=1\nmax=2\nuntil=2027-01-15T08:00:00Z\n")[0]

        XCTAssertEqual(BlockKind.faults(in: block), ["the number b has variant=ring and until. A countdown takes no variant"])
        XCTAssertNil(NumberReading(block: block).left)
    }

    func testTheMenuBarShowsTheNameAndTheTimeLeft() throws {
        let frame = Frame(text: "frame=\nactive=true\n\nnumber=bar\nclass=hidden menubar:flex\ntitle=Tea\nuntil=2027-01-15T08:00:00Z\n")
        let value = try XCTUnwrap(MetricValue(output: frame.barred))

        let mark = MenuBarMark(reading: MetricReading(label: "Timer", headerSymbol: "timer", value: value))

        XCTAssertEqual(mark?.content, .left(TimeLeft(end: end), title: "Tea"))
        XCTAssertEqual(mark?.summary, "Timer: Tea")
        XCTAssertNil(mark?.symbol)
    }
}
