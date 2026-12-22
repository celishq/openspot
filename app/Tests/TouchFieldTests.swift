import XCTest
@testable import OpenspotCore

final class TouchFieldTests: XCTestCase {
    private let size = CGSize(width: 289, height: 140)

    private func stroked(_ material: Skin.Material, airy: Double = 0, strength: Double = 0.9) -> SkinTouch {
        let touch = SkinTouch(size: size)
        touch.take(material: material, strength: strength, airy: airy)
        touch.enter(CGPoint(x: 20, y: 70))
        for step in 0..<60 {
            touch.enter(CGPoint(x: 20 + 250 * Double(step) / 59, y: 70))
            touch.advance(1.0 / 120)
        }
        return touch
    }

    private func lean(_ touch: SkinTouch) -> Float { touch.field.reach }

    private func timeToHalf(_ airy: Double) -> Double {
        let touch = stroked(.soft, airy: airy)
        let top = lean(touch)
        touch.leave()
        var time = 0.0
        while lean(touch) > top / 2, time < 10 {
            touch.advance(1.0 / 120)
            time += 1.0 / 120
        }
        return time
    }

    func testAStillHandMovesNothing() {
        let touch = SkinTouch(size: size)
        touch.take(material: .soft, strength: 0.9, airy: 0)
        touch.enter(CGPoint(x: 100, y: 70))
        for _ in 0..<60 { touch.advance(1.0 / 120) }

        XCTAssertEqual(lean(touch), 0)
    }

    func testAStrokeLeansHairAlongItself() {
        let touch = stroked(.soft)

        XCTAssertGreaterThan(touch.field.along, 4)
        XCTAssertGreaterThan(touch.field.along, 3 * touch.field.across)
    }

    func testHairComesBackAndTheHandComesToRest() {
        let touch = stroked(.soft)
        touch.leave()
        for _ in 0..<1200 { touch.advance(1.0 / 120) }

        XCTAssertEqual(lean(touch), 0)
        XCTAssertTrue(touch.isResting)
    }

    func testAnAirySoftGathersSlowerThanAFirmOne() {
        XCTAssertLessThan(timeToHalf(0), 0.6)
        XCTAssertGreaterThan(timeToHalf(0.8), 2 * timeToHalf(0))
    }

    func testHairNeverSwingsPastItsPlace() {
        for airy in [0, 0.25, 0.5, 0.88] {
            let touch = stroked(.soft, airy: airy)
            touch.leave()
            var crossings = 0
            var last: Float = 0
            for _ in 0..<600 {
                touch.advance(1.0 / 120)
                let now = touch.field.value(at: CGPoint(x: 144, y: 84)).y
                if abs(now) > 0.15 {
                    if last * now < 0 { crossings += 1 }
                    last = now
                }
            }
            XCTAssertEqual(crossings, 0, "airy \(airy)")
        }
    }

    func testAStrokeThroughWaterHeapsItAheadAndHollowsItBehind() {
        let touch = SkinTouch(size: size)
        touch.take(material: .liquid, strength: 0.9, airy: 0)
        touch.enter(CGPoint(x: 80, y: 70))
        for step in 0..<20 {
            touch.enter(CGPoint(x: 80 + 3 * Double(step), y: 70))
            touch.advance(1.0 / 120)
        }

        XCTAssertGreaterThan(touch.field.value(at: CGPoint(x: 144, y: 70)).x, 0)
        let behind = stride(from: 84.0, through: 132, by: 4).map { touch.field.value(at: CGPoint(x: $0, y: 70)).x }
        XCTAssertLessThan(behind.min() ?? 0, 0)
    }

    func testAPressOnWaterMakesOneRing() {
        let touch = SkinTouch(size: size)
        touch.take(material: .liquid, strength: 0.9, airy: 0)
        touch.enter(CGPoint(x: 144, y: 70))
        touch.press(true)
        for _ in 0..<30 { touch.advance(1.0 / 120) }

        let left = touch.field.value(at: CGPoint(x: 124, y: 70)).x
        let right = touch.field.value(at: CGPoint(x: 164, y: 70)).x
        XCTAssertNotEqual(left, 0)
        XCTAssertEqual(left, right, accuracy: 0.05)
    }

    func testWaterComesToRest() {
        let touch = stroked(.liquid)
        touch.leave()
        for _ in 0..<1800 { touch.advance(1.0 / 120) }

        XCTAssertTrue(touch.isResting)
    }

    func testAPressedStoneTipsTowardTheHandAndBack() {
        let touch = SkinTouch(size: size)
        touch.take(material: .hard, strength: 0.9, airy: 0)
        touch.enter(CGPoint(x: 280, y: 70))
        touch.press(true)
        for _ in 0..<60 { touch.advance(1.0 / 120) }
        XCTAssertGreaterThan(touch.tilt.dx, 0.2)

        touch.press(false)
        touch.leave()
        for _ in 0..<240 { touch.advance(1.0 / 120) }
        XCTAssertTrue(touch.isResting)
    }
}
