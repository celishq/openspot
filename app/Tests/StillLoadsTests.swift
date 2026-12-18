import XCTest
@testable import OpenspotCore

@MainActor
final class StillLoadsTests: XCTestCase {
    func testLoadsSettleOnceEachExpectedOneHasFinished() async throws {
        let loads = StillLoads()
        let icon = StillLoads.Key(part: UUID(), source: "icon")
        let picture = StillLoads.Key(part: UUID(), source: "picture")
        XCTAssertTrue(loads.isSettled)
        loads.expect(icon)
        loads.expect(picture)
        var hasSettled = false
        let wait = Task { await loads.settled(); hasSettled = true }

        loads.finish(icon)
        XCTAssertFalse(loads.isSettled)
        XCTAssertFalse(hasSettled)
        loads.finish(picture)
        await wait.value

        XCTAssertTrue(loads.isSettled)
    }

    func testAFinishedLoadThatIsDrawnAgainIsNotExpectedAgain() {
        let loads = StillLoads()
        let icon = StillLoads.Key(part: UUID(), source: "icon")
        loads.expect(icon)
        loads.finish(icon)

        loads.expect(icon)

        XCTAssertTrue(loads.isSettled)
    }

    func testLoadsThatReportToOuterLoadsHoldThemUntilEachLoadEnds() {
        let outer = StillLoads()
        let inner = StillLoads()
        let early = StillLoads.Key(part: UUID(), source: "early")
        let late = StillLoads.Key(part: UUID(), source: "late")
        inner.expect(early)

        inner.report(to: outer)
        inner.expect(late)

        XCTAssertFalse(outer.isSettled)
        inner.finish(early)
        XCTAssertFalse(outer.isSettled)
        inner.finish(late)
        XCTAssertTrue(outer.isSettled)
    }
}
