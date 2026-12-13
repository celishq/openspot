import XCTest
@testable import OpenspotCore

final class SleepWatchTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1000)
    private let studio = MacDisplay(id: 3, name: "Studio Display")
    private let builtIn = MacDisplay(id: 1, name: "Built-in Retina Display")

    private func at(_ seconds: TimeInterval) -> Date {
        start.addingTimeInterval(seconds)
    }

    func testADisplayThatGoesDarkOrLightsIsToldOnceWithItsName() {
        var watch = SleepWatch(lit: [builtIn, studio])

        XCTAssertEqual(watch.looks(at: at(0), lit: [builtIn, studio], idle: 0), [])
        XCTAssertEqual(watch.looks(at: at(1), lit: [builtIn], idle: 0), [.dark("Studio Display")])
        XCTAssertEqual(watch.looks(at: at(2), lit: [builtIn], idle: 0), [])
        XCTAssertEqual(watch.looks(at: at(3), lit: [builtIn, studio], idle: 0), [.lit("Studio Display")])
    }

    func testADisplayThatIsAsleepCountsAsDark() {
        var watch = SleepWatch(lit: [studio])

        XCTAssertEqual(watch.looks(at: at(1), lit: [MacDisplay(id: 3, name: "Studio Display", isAsleep: true)], idle: 0), [.dark("Studio Display")])
    }

    func testASleepAfterAFullWakeIsHeldAndASleepAfterABackgroundWakeTellsNothing() {
        var watch = SleepWatch(lit: [studio])

        XCTAssertEqual(watch.sleeps(at: at(0)), [.sleep(isHeld: true)])
        XCTAssertEqual(watch.sleeps(at: at(600)), [])
        XCTAssertEqual(watch.wakes(at: at(900), lit: [studio]), [.wake, .lit("Studio Display")])
        XCTAssertEqual(watch.sleeps(at: at(1000)), [.sleep(isHeld: true)])
    }

    func testADisplayThatANotificationLightsWhileTheMacSleepsTellsNothing() {
        var watch = SleepWatch(lit: [studio])
        _ = watch.sleeps(at: at(0))

        XCTAssertEqual(watch.looks(at: at(1), lit: [], idle: 1), [])
        XCTAssertEqual(watch.looks(at: at(120), lit: [studio], idle: 120), [])
        XCTAssertEqual(watch.looks(at: at(125), lit: [], idle: 125), [])
    }

    func testADisplayThatComesBackBeforeTheMacCouldSleepTellsThatThePersonIsBack() {
        var watch = SleepWatch(lit: [studio])
        _ = watch.sleeps(at: at(0))

        XCTAssertEqual(watch.looks(at: at(1), lit: [studio], idle: 1), [])
        XCTAssertEqual(watch.looks(at: at(3), lit: [], idle: 3), [])
        XCTAssertEqual(watch.looks(at: at(8), lit: [studio], idle: 8), [.lit("Studio Display")])
        XCTAssertEqual(watch.finishesAt, at(27))
    }

    func testInputAfterTheSleepStartedTellsThatThePersonIsBack() {
        var watch = SleepWatch(lit: [studio])
        _ = watch.sleeps(at: at(0))

        XCTAssertEqual(watch.looks(at: at(300), lit: [studio], idle: 299), [])
        XCTAssertEqual(watch.looks(at: at(301), lit: [studio], idle: 1), [.lit("Studio Display")])
    }

    func testTheKeyThatStartedTheSleepIsNoInput() {
        var watch = SleepWatch(lit: [studio])
        _ = watch.sleeps(at: at(0))

        XCTAssertEqual(watch.looks(at: at(3), lit: [studio], idle: 2.5), [])
    }

    func testAPersonWhoCameBackAndTouchedNothingGetsTheSleepOnceMoreUnheld() {
        var watch = SleepWatch(lit: [studio])
        _ = watch.sleeps(at: at(0))
        _ = watch.looks(at: at(3), lit: [], idle: 3)
        XCTAssertEqual(watch.looks(at: at(8), lit: [studio], idle: 8), [.lit("Studio Display")])

        XCTAssertEqual(watch.looks(at: at(27), lit: [studio], idle: 27), [.sleep(isHeld: false)])
        XCTAssertEqual(watch.sleeps(at: at(30)), [])
        XCTAssertEqual(watch.looks(at: at(200), lit: [studio], idle: 200), [])
    }

    func testAPersonWhoCameBackAndTouchedTheMacKeepsItAwake() {
        var watch = SleepWatch(lit: [studio])
        _ = watch.sleeps(at: at(0))
        _ = watch.looks(at: at(3), lit: [], idle: 3)
        _ = watch.looks(at: at(8), lit: [studio], idle: 8)

        XCTAssertEqual(watch.looks(at: at(27), lit: [studio], idle: 4), [])
        XCTAssertNil(watch.finishesAt)
        XCTAssertEqual(watch.sleeps(at: at(500)), [.sleep(isHeld: true)])
    }

    func testAPersonWhoComesBackAfterTheMacCouldHaveSleptGetsNoSecondSleep() {
        var watch = SleepWatch(lit: [studio])
        _ = watch.sleeps(at: at(0))
        _ = watch.looks(at: at(3), lit: [], idle: 3)

        XCTAssertEqual(watch.looks(at: at(30), lit: [studio], idle: 30), [.lit("Studio Display")])
        XCTAssertNil(watch.finishesAt)
        XCTAssertEqual(watch.looks(at: at(30.5), lit: [studio], idle: 30.5), [])
        XCTAssertEqual(watch.wakes(at: at(31), lit: [studio]), [.wake])
    }

    func testAFullWakeEndsTheWaitForTheSleepToFinish() {
        var watch = SleepWatch(lit: [studio])
        _ = watch.sleeps(at: at(0))
        _ = watch.looks(at: at(3), lit: [], idle: 3)
        _ = watch.looks(at: at(8), lit: [studio], idle: 8)

        XCTAssertEqual(watch.wakes(at: at(20), lit: [studio]), [.wake])
        XCTAssertEqual(watch.looks(at: at(27), lit: [studio], idle: 27), [])
    }

    func testAChangeOfTheDisplaysIsLookedAtSoonAndASleepLooksEachHalfSecond() {
        var watch = SleepWatch(lit: [studio])
        watch.lookSoon(at: at(0))

        XCTAssertEqual(watch.nextLook(at: at(0)), at(0.1))
        _ = watch.looks(at: at(0.1), lit: [studio], idle: 0)
        XCTAssertEqual(watch.nextLook(at: at(0.1)), at(0.5))
        _ = watch.sleeps(at: at(0.2))
        XCTAssertEqual(watch.nextLook(at: at(0.2)), at(0.7))
    }
}
