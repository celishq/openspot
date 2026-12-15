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
}
