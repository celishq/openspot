import XCTest
@testable import OpenspotCore

final class AlertQueueTests: XCTestCase {
    private func alert(_ title: String) throws -> PanelAlert {
        try PanelAlert(.init(notice: .init(title: title, timeout: "10m"), approve: "OK"), at: Date(timeIntervalSince1970: 1000))
    }

    private func fyi(_ title: String) throws -> PanelAlert {
        try PanelAlert(.init(notice: .init(title: title)), at: Date(timeIntervalSince1970: 1000))
    }

    private func queue(_ titles: [String]) throws -> AlertQueue {
        var queue = AlertQueue()
        for title in titles { XCTAssertTrue(queue.add(try alert(title))) }
        return queue
    }

    func testANewAlertJoinsAtTheEnd() throws {
        XCTAssertEqual(try queue(["a", "b", "c"]).alerts.map(\.title), ["a", "b", "c"])
    }

    func testAnAlertThatWaitsForAnAnswerGoesBeforeOneThatDoesNot() throws {
        var queue = AlertQueue()
        for alert in [try fyi("a"), try fyi("b"), try alert("c"), try alert("d")] { XCTAssertTrue(queue.add(alert)) }

        XCTAssertEqual(queue.alerts.map(\.title), ["c", "d", "a", "b"])
    }

    func testAFullQueueDropsItsOldestAlertThatWaitsForNothingForOneThatWaitsAndForNothingElse() throws {
        var queue = try queue((2...AlertQueue.limit).map(String.init))
        XCTAssertTrue(queue.add(try fyi("old")))

        XCTAssertFalse(queue.add(try fyi("new")))
        XCTAssertTrue(queue.add(try alert("ask")))

        XCTAssertEqual(queue.alerts.count, AlertQueue.limit)
        XCTAssertEqual(queue.alerts.last?.title, "ask")
    }

    func testAFullQueueTakesNoMore() throws {
        var queue = try queue((1...AlertQueue.limit).map(String.init))

        XCTAssertFalse(queue.add(try alert("more")))
        XCTAssertEqual(queue.alerts.count, AlertQueue.limit)
    }

    func testAChangedAlertKeepsItsPlaceAndMovesOnlyWhenItStartsOrStopsWaiting() throws {
        var queue = try queue(["a", "b"])
        XCTAssertTrue(queue.add(try fyi("c")))

        queue.replace(try alert("b2").taking(placeOf: queue.alerts[1]))
        XCTAssertEqual(queue.alerts.map(\.title), ["a", "b2", "c"])
        queue.replace(try fyi("b3").taking(placeOf: queue.alerts[1]))

        XCTAssertEqual(queue.alerts.map(\.title), ["a", "c", "b3"])
    }
}
