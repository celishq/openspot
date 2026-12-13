import XCTest
@testable import OpenspotCore

final class MenuBarMarkTests: XCTestCase {
    private func mark(_ value: MetricValue?, label: String = "Label") -> MenuBarMark? {
        MenuBarMark(reading: MetricReading(label: label, value: value))
    }

    func testRowsCountEachToneWithTheWorstFirstAndNoEmptyCount() {
        let rows: [MetricValue.Row] = [
            .init(title: "a", tone: .good), .init(title: "b", tone: .bad), .init(title: "c"),
            .init(title: "d", tone: .good)
        ]

        let shown = mark(MetricValue(title: "4", symbol: "star", rows: rows))

        XCTAssertEqual(shown?.symbol, "star")
        XCTAssertEqual(shown?.content, .counts([.init(tone: .bad, count: 1), .init(tone: .good, count: 2), .init(tone: nil, count: 1)]))
    }

    func testEachOtherKindShowsItsOwnMark() {
        XCTAssertEqual(mark(MetricValue(title: "3"))?.content, .text("3"))
        XCTAssertEqual(mark(MetricValue(title: "50%", number: .of("value=50\nmax=100\nvariant=ring")))?.content, .ring(fill: 0.5, title: "50%"))
        XCTAssertEqual(mark(MetricValue(title: "Up", tone: .good))?.content, .status("Up"))
        XCTAssertEqual(mark(MetricValue(title: "Up", tone: .good))?.tone, .good)
    }

    func testATrendKeepsItsNewestBarsScaledFromZero() {
        let points = (1...10).map(Double.init)
        let line = points.map { "value=\(Int($0))" }.joined(separator: "\n")

        XCTAssertEqual(mark(MetricValue(title: "10", number: .series(line)))?.content, .bars(Array(points.suffix(MenuBarMark.barCount)).map { $0 / 10 }, title: "10"))
    }

    func testNothingShowsBeforeTheFirstValueOrWhenTheMetricHidesIt() {
        XCTAssertNil(mark(nil))
        XCTAssertNil(mark(MetricValue(title: "0", isHidden: true)))
    }

    func testAFailedReadKeepsTheMarkAndItsValueAndDimsItUntilTheNextValue() {
        var reading = MetricReading(label: "L", value: MetricValue(title: "3"))
        XCTAssertEqual(MenuBarMark(reading: reading)?.isStale, false)

        reading.markStale()

        XCTAssertEqual(MenuBarMark(reading: reading)?.isStale, true)
        XCTAssertEqual(reading.value?.title, "3")
        XCTAssertTrue(reading.isStale)
        reading.take(MetricValue(title: "4"))
        XCTAssertFalse(reading.isStale)
    }

    func testTheSummaryNamesTheMetricAndItsValue() {
        XCTAssertEqual(mark(MetricValue(title: "3 open"), label: "Pull requests")?.summary, "Pull requests: 3 open")
    }
}
