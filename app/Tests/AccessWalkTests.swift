import XCTest
@testable import OpenspotCore

final class AccessWalkTests: XCTestCase {
    private var walk = AccessWalk()

    func testAWalkWithNoStepLeftHoldsNoGrant() {
        var done = AccessGrant(spot: nil, steps: [.calendars])
        done.take([.calendars: .allowed])

        walk.begin(done, inWindow: false)

        XCTAssertNil(walk.grant)
    }

    func testAStepThatNeedsARestartIsAskedFirstThenRestarts() {
        walk.begin(AccessGrant(spot: nil, steps: [.screen]), inWindow: false)

        XCTAssertEqual(walk.allow(), .ask(.screen))
        XCTAssertEqual(walk.grant?.allow, "Open System Settings")
        walk.ask()
        XCTAssertEqual(walk.grant?.allow, "Quit & Reopen")
        XCTAssertEqual(walk.allow(), .restart)
        XCTAssertEqual(walk.grant?.restarted, [.screen])
    }

    func testOnlyAStepThatNeedsARestartIsKeptForTheNextStart() {
        walk.begin(AccessGrant(spot: "standup", steps: [.calendars]), inWindow: false)
        XCTAssertNil(walk.kept)

        walk.begin(AccessGrant(spot: "standup", steps: [.screen]), inWindow: false)
        XCTAssertEqual(walk.kept, ["standup", "screen"])
    }

    func testTheAppToDragShowsOnlyForTheAskedStepWhileSettingsIsInFront() {
        walk.begin(AccessGrant(spot: nil, steps: [.accessibility]), inWindow: false)
        XCTAssertNil(walk.dragged(inSettings: true))

        _ = walk.allow()
        XCTAssertEqual(walk.dragged(inSettings: true), .accessibility)
        XCTAssertNil(walk.dragged(inSettings: false))

        XCTAssertTrue(walk.take([.accessibility: .allowed]))
        XCTAssertNil(walk.dragged(inSettings: true))
    }

    func testAStatusThatChangesNothingTellsNoOne() {
        walk.begin(AccessGrant(spot: nil, steps: [.calendars, .screen]), inWindow: false)

        XCTAssertFalse(walk.take([.calendars: .denied]))
        XCTAssertTrue(walk.take([.calendars: .allowed]))
        XCTAssertFalse(walk.take([.calendars: .allowed]))
    }

    func testAnAskedStepIsStillAskedInTheNextWalkUntilTheAppStartsAgain() {
        walk.begin(AccessGrant(spot: "a", steps: [.screen]), inWindow: true)
        walk.ask()
        walk.end()
        XCTAssertNil(walk.grant)

        walk.begin(AccessGrant(spot: "b", steps: [.screen]), inWindow: false)

        XCTAssertEqual(walk.grant?.allow, "Quit & Reopen")
        XCTAssertEqual(walk.grant?.inWindow, false)
    }

    func testAWalkThatStartsDuringOneInAWindowStaysInTheWindow() {
        walk.begin(AccessGrant(spot: "a", steps: [.screen]), inWindow: true)
        walk.begin(AccessGrant(spot: "b", steps: [.screen]), inWindow: false)

        XCTAssertEqual(walk.grant?.inWindow, true)
    }
}
