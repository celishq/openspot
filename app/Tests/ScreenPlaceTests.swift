import XCTest
@testable import OpenspotCore

final class ScreenPlaceTests: XCTestCase {
    private let main = ScreenPlace.Screen(frame: CGRect(x: 0, y: 0, width: 1496, height: 967), area: CGRect(x: 0, y: 86, width: 1496, height: 852))
    private let left = ScreenPlace.Screen(frame: CGRect(x: -2560, y: -288, width: 2560, height: 1440), area: CGRect(x: -2560, y: -288, width: 2560, height: 1410))
    private let size = CGSize(width: 640, height: 720)
    private let toast = CGSize(width: 200, height: 68)
    private let item = CGRect(x: 1000, y: 938, width: 33, height: 29)
    private let pointer = CGPoint(x: 10, y: 10)
    private let window = CGRect(x: -2000, y: 100, width: 800, height: 600)

    private var place: ScreenPlace {
        ScreenPlace(screens: [main, left])
    }

    func testAFloatCentresOnThePointerAndStaysWholeOnItsScreen() {
        let float = CGSize(width: 289, height: 200)

        XCTAssertEqual(place.origin(of: float, at: .pointer(CGPoint(x: 700, y: 500))), CGPoint(x: 555, y: 400))
        XCTAssertEqual(place.origin(of: float, at: .pointer(CGPoint(x: 1490, y: 960))), CGPoint(x: 1207, y: 738))
        XCTAssertEqual(place.origin(of: float, at: .pointer(CGPoint(x: -2550, y: -280))), CGPoint(x: -2560, y: -288))
    }

    func testAFloatAtTheTextCursorOpensJustUnderItsLineFromItsLeftEdge() {
        let caret = CGRect(x: 400, y: 600, width: 1, height: 18)

        XCTAssertEqual(place.origin(of: CGSize(width: 289, height: 200), at: .caret(caret)), CGPoint(x: 400, y: 395))
    }

    func testAFloatAtTheTextCursorNearTheFootOpensAboveItsLineAndStaysWhole() {
        let float = CGSize(width: 289, height: 200)

        XCTAssertEqual(place.origin(of: float, at: .caret(CGRect(x: 400, y: 150, width: 1, height: 18))), CGPoint(x: 400, y: 173))
        XCTAssertEqual(place.origin(of: float, at: .caret(CGRect(x: 1400, y: 600, width: 1, height: 18))), CGPoint(x: 1207, y: 395))
    }

    func testADropdownHangsUnderItsMenuBarItemFromItsLeftEdge() {
        XCTAssertEqual(place.origin(of: CGSize(width: 289, height: 200), at: .menuItem(item)), CGPoint(x: 1000, y: 733))
    }

    func testADropdownNearTheEdgeStaysWholeOnTheScreenOfItsItem() {
        XCTAssertEqual(place.origin(of: CGSize(width: 289, height: 200), at: .menuItem(CGRect(x: 1450, y: 938, width: 33, height: 29))), CGPoint(x: 1207, y: 733))
        XCTAssertEqual(place.origin(of: CGSize(width: 289, height: 900), at: .menuItem(item)), CGPoint(x: 1000, y: 86))
    }

    func testAToastHangsUnderTheItemInTheMenuBarOfTheScreenItBelongsTo() {
        let edge = CGRect(x: 1450, y: 938, width: 33, height: 29)
        let cases: [(name: String, under: CGRect?, window: CGRect?, pointer: CGPoint, origin: CGPoint)] = [
            ("centred under the menu bar item as high as the system HUD", item, nil, pointer, CGPoint(x: 916, y: 876)),
            ("under an item near the edge it stays whole on the screen", edge, nil, pointer, CGPoint(x: 1296, y: 876)),
            ("with no item it sits at the top centre of the main screen", nil, nil, pointer, CGPoint(x: 648, y: 876)),
            ("under the item's place in the menu bar of the front window's screen", item, window, pointer, CGPoint(x: -580, y: 1060)),
            ("with no window in the menu bar of the pointer's screen", item, nil, CGPoint(x: -1000, y: 10), CGPoint(x: -580, y: 1060)),
            ("with no item at the top centre of the front window's screen", nil, window, pointer, CGPoint(x: -1380, y: 1060))
        ]

        for test in cases {
            XCTAssertEqual(place.origin(ofToast: toast, inset: 16, under: test.under, window: test.window, pointer: test.pointer), test.origin, test.name)
        }
    }

    func testAToastShowsOverThePanelWhileOpenspotHoldsTheFrontAndElseOverTheFrontWindow() {
        let left = CGRect(x: -1600, y: 229, width: 640, height: 720)
        let centred = CGRect(x: 428, y: 185, width: 640, height: 720)
        let cases: [(name: String, panel: CGRect, isPanelShown: Bool, isAppInFront: Bool, front: CGRect?, window: CGRect?)] = [
            ("over the panel while it shows", left, true, true, item, left),
            ("over the front window once the panel closes", centred, false, false, window, window),
            ("over the front window once the panel closes with Openspot in front", centred, false, true, window, window),
            ("over the panel that closed while Openspot is in front with no window", left, false, true, nil, left),
            ("nowhere with no window and another app in front", left, false, false, nil, nil)
        ]

        for test in cases {
            XCTAssertEqual(ScreenPlace.toastWindow(panel: test.panel, isPanelShown: test.isPanelShown, isAppInFront: test.isAppInFront, front: { test.front }), test.window, test.name)
        }
    }

    func testThePanelOpensCentredOnTheScreenOfTheFrontWindowElseOfThePointerElseOnTheMain() {
        let one = ScreenPlace(screens: [main])
        let cases: [(name: String, place: ScreenPlace, window: CGRect?, pointer: CGPoint, origin: CGPoint)] = [
            ("it sits as a centred window sits", one, nil, CGPoint(x: 10, y: 10), CGPoint(x: 428, y: 185)),
            ("with one screen it opens there wherever the window is", one, CGRect(x: 100, y: 100, width: 800, height: 600), CGPoint(x: 10, y: 10), CGPoint(x: 428, y: 185)),
            ("with one screen it opens there with a window and a pointer off it", one, CGRect(x: -2000, y: 100, width: 800, height: 600), CGPoint(x: 9000, y: 9000), CGPoint(x: 428, y: 185)),
            ("on the screen of the front window", place, CGRect(x: -2000, y: 100, width: 800, height: 600), CGPoint(x: 10, y: 10), CGPoint(x: -1600, y: 229)),
            ("a window on two screens takes the screen that holds more of it", place, CGRect(x: -300, y: 100, width: 1000, height: 600), CGPoint(x: -1000, y: 10), CGPoint(x: 428, y: 185)),
            ("with no window on the screen of the pointer", place, nil, CGPoint(x: -1000, y: 10), CGPoint(x: -1600, y: 229)),
            ("a pointer off every screen takes the main screen", place, nil, CGPoint(x: 9000, y: 9000), CGPoint(x: 428, y: 185))
        ]

        for test in cases {
            XCTAssertEqual(test.place.origin(of: size, window: test.window, pointer: test.pointer), test.origin, test.name)
        }
    }

    func testAToastAnchorKeepsTheToastUnderTheItemAndShiftsAWideOneOntoTheScreen() throws {
        let anchor = try XCTUnwrap(place.toastAnchor(inset: 16, under: CGRect(x: 1450, y: 938, width: 33, height: 29), window: nil, pointer: pointer))

        XCTAssertEqual(anchor.midX, 1466.5)
        XCTAssertEqual(anchor.top, 944)
        XCTAssertEqual(anchor.shift(for: 20), 0)
        XCTAssertEqual(anchor.midX + anchor.shift(for: 200) + 100, main.area.maxX)
    }

    func testAKeptTopCentreOnAScreenIsWhereThePanelOpensWhateverWindowIsInFront() {
        XCTAssertEqual(place.origin(of: size, keptTop: CGPoint(x: 420, y: 840), window: window, pointer: pointer), CGPoint(x: 100, y: 120))
    }

    func testAKeptTopCentreHoldsForEachWidthOfThePanel() throws {
        let top = CGPoint(x: 420, y: 840)
        for width in [469.0, 789.0] {
            let size = CGSize(width: width, height: 720)
            let origin = try XCTUnwrap(place.origin(of: size, keptTop: top, window: nil, pointer: pointer))
            let frame = CGRect(origin: origin, size: size)

            XCTAssertEqual(CGPoint(x: frame.midX, y: frame.maxY), top)
        }
    }

    func testAKeptPlaceOffEveryScreenFallsBackToTheCentredPlace() {
        let one = ScreenPlace(screens: [main])

        XCTAssertEqual(one.origin(of: size, keptTop: CGPoint(x: -2000, y: 100), window: nil, pointer: pointer), CGPoint(x: 428, y: 185))
    }

    func testAWindowFrameCountsFromTheBottomLeftOfTheMainScreen() {
        let bounds = CGRect(x: -2000, y: 100, width: 800, height: 600)

        XCTAssertEqual(ScreenPlace.frame(ofBounds: bounds, mainHeight: 967), CGRect(x: -2000, y: 267, width: 800, height: 600))
    }
}
