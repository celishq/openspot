import XCTest
@testable import OpenspotCore

final class CalendarReachTests: XCTestCase {
    func testAReachRunsFromYesterdayToTheEndOfItsLastDayAcrossADaylightSavingChange() throws {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "Europe/Berlin"))
        let now = try XCTUnwrap(calendar.date(from: DateComponents(year: 2026, month: 3, day: 28, hour: 12)))

        let interval = CalendarReach(days: 2).interval(at: now, in: calendar)

        XCTAssertEqual(interval.start, calendar.date(from: DateComponents(year: 2026, month: 3, day: 27)))
        XCTAssertEqual(interval.end, calendar.date(from: DateComponents(year: 2026, month: 3, day: 30)))
    }
}
