import XCTest
@testable import OpenspotCore

final class AlertStackTests: XCTestCase {
    private func alert(_ title: String) throws -> PanelAlert {
        try PanelAlert(.init(notice: .init(title: title, timeout: "10m"), approve: "OK"), at: Date(timeIntervalSince1970: 1000))
    }

    private func stack(_ titles: [String]) throws -> AlertStack {
        var stack = AlertStack()
        for title in titles { XCTAssertTrue(stack.add(try alert(title))) }
        return stack
    }

    func testANewAlertJoinsAtTheEndAndTheOldestKeepsShowing() throws {
        let stack = try stack(["a", "b", "c"])

        XCTAssertEqual(stack.alerts.map(\.title), ["a", "b", "c"])
        XCTAssertEqual(stack.shown?.title, "a")
    }

    private func fyi(_ title: String) throws -> PanelAlert {
        try PanelAlert(.init(notice: .init(title: title)), at: Date(timeIntervalSince1970: 1000))
    }

    func testAnAlertThatWaitsForAnAnswerGoesBeforeOneThatDoesNotAndTheShownOneStays() throws {
        var stack = AlertStack()
        for alert in [try fyi("a"), try fyi("b"), try alert("c"), try alert("d")] { XCTAssertTrue(stack.add(alert)) }

        XCTAssertEqual(stack.alerts.map(\.title), ["c", "d", "a", "b"])
        XCTAssertEqual(stack.shown?.title, "a")
        stack.rewind()
        XCTAssertEqual(stack.shown?.title, "c")
    }

    func testAFullStackDropsItsOldestAlertThatWaitsForNothingForOneThatWaitsAndForNothingElse() throws {
        var stack = try stack((2...AlertStack.limit).map(String.init))
        XCTAssertTrue(stack.add(try fyi("old")))

        XCTAssertFalse(stack.add(try fyi("new")))
        XCTAssertTrue(stack.add(try alert("ask")))

        XCTAssertEqual(stack.alerts.count, AlertStack.limit)
        XCTAssertEqual(stack.alerts.last?.title, "ask")
    }

    func testAStepStopsAtEachEnd() throws {
        var stack = try stack(["a", "b"])

        stack.step(by: -1)
        XCTAssertEqual(stack.shown?.title, "a")
        stack.step(by: 1)
        stack.step(by: 1)
        XCTAssertEqual(stack.shown?.title, "b")
    }

    func testTheNextAlertShowsWhenTheShownOneLeavesAndTheOneBeforeWhenItWasTheLast() throws {
        var stack = try stack(["a", "b", "c"])
        stack.step(by: 1)

        stack.remove([stack.alerts[1].id])
        XCTAssertEqual(stack.shown?.title, "c")
        stack.remove([stack.alerts[1].id])
        XCTAssertEqual(stack.shown?.title, "a")
        stack.remove([stack.alerts[0].id])
        XCTAssertNil(stack.shown)
    }

    func testTheShownAlertStaysWhenAnotherOneLeaves() throws {
        var stack = try stack(["a", "b", "c"])
        stack.show(stack.alerts[2].id)

        stack.remove([stack.alerts[0].id])

        XCTAssertEqual(stack.shown?.title, "c")
    }

    func testAFullStackTakesNoMore() throws {
        var stack = try stack((1...AlertStack.limit).map(String.init))

        XCTAssertFalse(stack.add(try alert("more")))
        XCTAssertEqual(stack.alerts.count, AlertStack.limit)
    }

    func testTheStackIsAsTallAsItsTallestAlertSoAStepMovesNoSpot() throws {
        var stack = AlertStack()
        XCTAssertEqual(stack.room(columns: 4), 0)
        XCTAssertTrue(stack.add(try fyi("short")))
        let short = stack.room(columns: 4)
        XCTAssertTrue(stack.add(try alert("ask")))
        let tall = stack.room(columns: 4)

        XCTAssertGreaterThan(tall, short)
        stack.step(by: -1)
        XCTAssertEqual(stack.room(columns: 4), tall)
    }

    func testAChangedAlertKeepsItsPlaceAndMovesOnlyWhenItStartsOrStopsWaiting() throws {
        var stack = try stack(["a", "b"])
        XCTAssertTrue(stack.add(try fyi("c")))
        stack.step(by: 1)

        stack.replace(try alert("b2").taking(placeOf: stack.alerts[1]))
        XCTAssertEqual(stack.alerts.map(\.title), ["a", "b2", "c"])
        stack.replace(try fyi("b3").taking(placeOf: stack.alerts[1]))

        XCTAssertEqual(stack.alerts.map(\.title), ["a", "c", "b3"])
        XCTAssertEqual(stack.shown?.title, "b3")
    }
}
