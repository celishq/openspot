import XCTest
@testable import OpenspotCore

final class PasteUseTests: XCTestCase {
    func testAPasteNeedsThePasteUseAndACopyOnlyTheClipboard() {
        XCTAssertEqual(SpotUseCall(arguments: ["clipboard", "paste"], of: "x")?.use, .paste)
        XCTAssertEqual(SpotUseCall(arguments: ["clipboard", "copy", "a"], of: "x")?.use, .clipboard)
    }

    func testEachShippedSpotThatPastesDeclaresPaste() throws {
        for folder in Repo.spotFolders {
            let scan = try SpotsFolder(url: Repo.root.appendingPathComponent(folder)).scan()
            for spot in scan.spots where WrittenCalls.calls(in: try String(contentsOf: spot.url, encoding: .utf8)).contains(["clipboard", "paste"]) {
                XCTAssertTrue(spot.uses.contains(.paste), "\(folder)/\(spot.id)")
            }
        }
    }

    func testEmojiOpensWithNoAccessAndOnlyItsPasteWaitsForAccessibility() throws {
        let emoji = try XCTUnwrap(try SpotsFolder(url: Repo.root.appendingPathComponent("core")).scan().spots.first { $0.id == "emoji" })

        let standing = SpotStanding(emoji, statuses: [.accessibility: .denied], last: [:], refused: [:])

        XCTAssertEqual(standing.readiness, .ready)
        XCTAssertEqual(standing.lockedActions, ["paste": [.accessibility]])
    }
}
