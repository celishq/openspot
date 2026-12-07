import SwiftUI
import XCTest
@testable import OpenspotCore

final class SpringEndTests: XCTestCase {
    func testThePathOfTheRuleIsTheSpringOfSwiftUI() {
        for (duration, bounce) in [(MotionTokens.grow, 0.0), (MotionTokens.press, MotionTokens.pressBounce)] {
            let end = SpringEnd(duration: duration, bounce: bounce)
            let spring = Spring(duration: duration, bounce: bounce)
            for step in 0...200 {
                let time = duration * Double(step) / 50
                XCTAssertEqual(end.path(at: time).offset, 1 - spring.value(target: 1.0, time: time), accuracy: 1e-9)
                XCTAssertEqual(end.path(at: time).speed, abs(spring.velocity(target: 1.0, time: time)), accuracy: 1e-6)
            }
        }
    }

    func testEachSpringEndsWhenTheLongestTravelHasLessThanHalfAPointLeft() {
        for (duration, bounce) in [(MotionTokens.grow, 0.0), (MotionTokens.move, 0.0), (MotionTokens.press, MotionTokens.pressBounce)] {
            let end = SpringEnd(duration: duration, bounce: bounce)
            let travel = MotionTokens.longestTravel
            let rest = end.path(at: end.end() ?? 0)
            let before = end.path(at: (end.end() ?? 0) - duration / 100)

            XCTAssertLessThan(abs(rest.offset) * travel, MotionTokens.visibleTravel)
            XCTAssertLessThan(end.reach(offset: abs(rest.offset), speed: rest.speed) * travel, MotionTokens.visibleTravel)
            XCTAssertGreaterThanOrEqual(end.reach(offset: abs(before.offset), speed: before.speed) * travel, MotionTokens.visibleTravel)
        }
    }

    func testAUnitValueEndsAtTheSameTimeWithTheMatchingFraction() {
        let end = SpringEnd(duration: MotionTokens.grow, bounce: 0)
        let rest = end.path(at: end.end() ?? 0)

        XCTAssertLessThan(abs(rest.offset), MotionTokens.restFraction)
        XCTAssertTrue(end.isDone(offset: abs(rest.offset), speed: rest.speed, travel: 1))
        XCTAssertFalse(end.isDone(offset: abs(rest.offset) * 2, speed: rest.speed * 2, travel: 1))
    }

    func testARetargetWithSpeedEndsLaterThanAStartFromRest() {
        let end = SpringEnd(duration: MotionTokens.grow, bounce: 0)

        XCTAssertGreaterThan(end.reach(offset: 0.001, speed: 5), end.reach(offset: 0.001, speed: 0))
        XCTAssertEqual(end.reach(offset: 0.25, speed: 0), 0.25, accuracy: 1e-12)
        XCTAssertFalse(end.isDone(offset: 0, speed: 5, travel: 1))
    }

    func testOnlyASpringThatSettlesHasAnEnd() {
        for (bounce, ends) in [(0.99, true), (1.0, false), (1.5, false), (4.0, false)] {
            XCTAssertEqual(SpringEnd(duration: MotionTokens.grow, bounce: bounce).end() != nil, ends, "bounce \(bounce)")
        }
    }
}
