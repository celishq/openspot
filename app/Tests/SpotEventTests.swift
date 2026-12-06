import XCTest
@testable import OpenspotCore

final class SpotEventTests: XCTestCase {
    func testTheWordsTableOfTheReferenceListsEachSpotEventOnce() throws {
        let text = try RepoDoc("docs/reference/spot-toml.md").text
        let table = text.components(separatedBy: "## Words Openspot calls\n").dropFirst().first?.components(separatedBy: "\n\n").first { $0.hasPrefix("| Word") } ?? ""
        let listed = table.split(separator: "\n").compactMap { line -> String? in
            guard line.hasPrefix("| `openspot.") else { return nil }
            let word = line.dropFirst(3).prefix { $0 != "`" }.description
            return word.contains("<") ? nil : word
        }

        XCTAssertEqual(listed.count, Set(listed).count)
        XCTAssertEqual(Set(listed), Set(SpotEvent.all.map(\.name) + [EventName.attachmentPick, EventName.settingChange]))
    }

    func testAnEventThatTakesNoValueIsMarkedSo() {
        XCTAssertEqual(SpotEvent.named(EventName.calendarChange)?.takesValue, false)
        XCTAssertEqual(SpotEvent.named(EventName.powerChange)?.takesValue, true)
        XCTAssertNil(SpotEvent.named("openspot.sheet.close"))
        XCTAssertNil(SpotEvent.named("power.change"))
    }
}
