import XCTest
@testable import OpenspotCore

final class CronLineTests: XCTestCase {
    private struct Case: Decodable {
        let line: String
        let isCron: Bool?
        let after: Date?
        let next: Date?
    }

    func testALineIsDueWhenItIsDueOnAServer() throws {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        let cases = try decoder.decode([Case].self, from: Data(contentsOf: Repo.root.appendingPathComponent("app/Tests/Vectors/cron.json")))
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = try XCTUnwrap(TimeZone(identifier: "UTC"))

        for each in cases {
            let line = CronLine(each.line)
            XCTAssertEqual(line != nil, each.isCron ?? true, each.line)
            guard let line, let after = each.after else { continue }
            XCTAssertEqual(line.next(after: after, calendar: calendar), each.next, each.line)
        }
    }
}
