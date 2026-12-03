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
            for spot in scan.spots where KeptCalls.shared.read(spot).contains(["clipboard", "paste"]) {
                XCTAssertTrue(spot.uses.contains(.paste), "\(folder)/\(spot.id)")
            }
        }
    }
}
