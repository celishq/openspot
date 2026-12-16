import XCTest
@testable import OpenspotCore

final class RequestStackTests: XCTestCase {
    private func request(_ title: String) throws -> PanelRequest {
        try PanelRequest(frame: "frame=\ntitle=\(title)\n\nbutton=ok\ntitle=OK\n", sender: nil, lasts: 600, at: Date(timeIntervalSince1970: 1000))
    }

    private func stack(_ titles: [String]) throws -> RequestStack {
        var stack = RequestStack()
        for title in titles { XCTAssertTrue(stack.add(try request(title))) }
        return stack
    }

    func testANewRequestJoinsAtTheEndAndTheOldestKeepsShowing() throws {
        let stack = try stack(["a", "b", "c"])

        XCTAssertEqual(stack.requests.map(\.title), ["a", "b", "c"])
        XCTAssertEqual(stack.shown?.title, "a")
    }

    func testAStepStopsAtEachEnd() throws {
        var stack = try stack(["a", "b"])

        stack.step(by: -1)
        XCTAssertEqual(stack.shown?.title, "a")
        stack.step(by: 1)
        stack.step(by: 1)
        XCTAssertEqual(stack.shown?.title, "b")
    }

    func testTheNextRequestShowsWhenTheShownOneLeavesAndTheOneBeforeWhenItWasTheLast() throws {
        var stack = try stack(["a", "b", "c"])
        stack.step(by: 1)

        stack.remove([stack.requests[1].id])
        XCTAssertEqual(stack.shown?.title, "c")
        stack.remove([stack.requests[1].id])
        XCTAssertEqual(stack.shown?.title, "a")
        stack.remove([stack.requests[0].id])
        XCTAssertNil(stack.shown)
    }

    func testTheShownRequestStaysWhenAnotherOneLeaves() throws {
        var stack = try stack(["a", "b", "c"])
        stack.show(stack.requests[2].id)

        stack.remove([stack.requests[0].id])

        XCTAssertEqual(stack.shown?.title, "c")
    }

    func testAFullStackTakesNoMore() throws {
        var stack = try stack((1...RequestStack.limit).map(String.init))

        XCTAssertFalse(stack.add(try request("more")))
        XCTAssertEqual(stack.requests.count, RequestStack.limit)
    }
}
