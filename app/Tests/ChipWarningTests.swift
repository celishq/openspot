import XCTest
@testable import OpenspotCore

final class ChipWarningTests: XCTestCase {
    func testEachWarningThatOpenspotWritesOnAChipFitsTheLinesUnderTheField() {
        let longestApp = Browser.builtIn.compactMap(\.name).max { $0.count < $1.count } ?? ""
        let warnings = [
            ReadRefusal(reader: "the selected text", access: .accessibility).errorDescription ?? "",
            ReadRefusal(reader: longestApp, access: .automation).errorDescription ?? "",
            "\(longestApp) didn't answer",
            "Reading \(longestApp)…"
        ]

        for warning in warnings {
            XCTAssertLessThanOrEqual(SpotTokens.detailsCaptionLines(of: warning), SpotTokens.detailsCaptionLineLimit, warning)
        }
    }

    func testTheLongestWarningFitsTheRoomTheDetailsKeep() {
        XCTAssertLessThanOrEqual(SpotTokens.detailsHeight(lines: 0, captionLines: SpotTokens.detailsCaptionLineLimit), SpotTokens.detailsHeight(lines: SpotTokens.detailsLineLimit))
    }
}
