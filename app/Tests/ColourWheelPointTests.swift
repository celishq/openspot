import XCTest
@testable import OpenspotCore

final class ColourWheelPointTests: XCTestCase {
    func testEachColourComesBackFromItsPointOnTheWheel() throws {
        for text in ["#FF0000", "#00FF00", "#0000FF", "#336699", "#F2C14E", "#808080", "#000000", "#FFFFFF"] {
            let colour = try XCTUnwrap(HexColor(text: text))
            XCTAssertEqual(ColourWheelPoint(of: colour).colour.text, text)
        }
    }

    func testThePlaceOnTheWheelGivesTheSameHueAndSaturation() throws {
        let point = ColourWheelPoint(of: try XCTUnwrap(HexColor(text: "#336699")))
        let place = point.place
        let back = ColourWheelPoint(atX: place.x, y: place.y, brightness: point.brightness)

        XCTAssertEqual(back.colour.text, "#336699")
    }

    func testThePlaceOfAGreyIsTheMiddleAndAPlaceOutsideTheWheelIsItsRim() {
        XCTAssertEqual(ColourWheelPoint(of: HexColor(red: 0.5, green: 0.5, blue: 0.5)).saturation, 0)
        XCTAssertEqual(ColourWheelPoint(atX: 2, y: 0, brightness: 1).colour.text, "#FF0000")
    }
}
