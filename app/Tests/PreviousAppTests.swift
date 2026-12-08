import XCTest
@testable import OpenspotCore

final class PreviousAppTests: XCTestCase {
    func testTheAppBeforeAShowIsTheLastOtherAppAndADismissReturnsThere() {
        let cases: [(name: String, shows: [String?], app: String?, returnsToOwn: Bool)] = [
            ("a show over Openspot keeps the app before and returns to Openspot", ["Safari", "Openspot"], "Safari", true),
            ("a show over another app records it and returns to it", ["Safari", "Mail"], "Mail", false),
            ("a show over no app forgets the app before", ["Safari", nil], nil, false),
            ("a spot window that takes the focus over another app is where a dismiss returns", ["Safari", "Mail", "Openspot"], "Mail", true),
            ("a show over another app after Openspot returns to it", ["Openspot", "Safari"], "Safari", false)
        ]

        for test in cases {
            var previous = PreviousApp<String>()

            for app in test.shows { previous.show(over: app, own: "Openspot") }

            XCTAssertEqual(previous.app, test.app, test.name)
            XCTAssertEqual(previous.returnsToOwn, test.returnsToOwn, test.name)
        }
    }
}
