import XCTest
@testable import OpenspotCore

final class SkinGuessTests: XCTestCase {
    private func guess(_ labels: [String: Double], coherence: Double = 0.4, spread: Double = 0.2, tone: Double = 0.05) -> SkinGuess {
        SkinGuess(facts: SkinTexture.Facts(coherence: coherence, spread: spread, tone: tone, detail: 12), labels: labels)
    }

    func testFurIsSoftWithStraightStrandsAndAFirmTouch() {
        let fur = guess(["cord": 0.17, "yarn": 0.17], coherence: 0.73)

        XCTAssertEqual(fur.material, .soft)
        XCTAssertEqual(fur.lay, .pieces)
        XCTAssertEqual(fur.shape, 1)
        XCTAssertLessThan(fur.touch, 0.15)
    }

    func testACurlyCoatIsSoftInTheMiddleOfTheScale() {
        let coat = guess(["textile": 0.4], coherence: 0.42)

        XCTAssertEqual(coat.material, .soft)
        XCTAssertEqual(coat.shape, 0.42, accuracy: 0.1)
    }

    func testAPlainCloudIsSoftAndAiry() {
        let cloud = guess(["sky": 0.9, "cloudy": 0.8, "outdoor": 0.8])

        XCTAssertEqual(cloud.material, .soft)
        XCTAssertEqual(cloud.shape, 0)
        XCTAssertGreaterThan(cloud.touch, 0.6)
    }

    func testStoneAndWoodAreHardAndWaterIsLiquid() {
        XCTAssertEqual(guess(["rocks": 0.8]).material, .hard)
        XCTAssertEqual(guess(["wood_natural": 0.7], tone: 0.14).material, .hard)
        XCTAssertEqual(guess(["liquid": 0.6, "water": 0.6]).material, .liquid)
    }

    func testASceneIsFlatOverThePanel() {
        XCTAssertEqual(guess(["outdoor": 0.9, "sky": 0.9, "rocks": 0.66, "land": 0.5], tone: 0.19).material, .flat)
        XCTAssertEqual(guess(["cat": 0.9], spread: 0.82, tone: 0.16).lay, .panel)
        XCTAssertEqual(guess([:]).material, .flat)
    }
}
