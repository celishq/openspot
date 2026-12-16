import XCTest
@testable import OpenspotCore

final class PlacedFolderTests: XCTestCase {
    private static func folder(_ words: String, at url: URL) throws {
        try FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        try Data(words.utf8).write(to: url.appendingPathComponent("file"))
    }

    func testAFolderPutInThePlaceOfAnotherNeverLeavesThePlaceEmpty() async throws {
        let root = try temporaryFolder()
        let place = root.appendingPathComponent("place", isDirectory: true)
        try Self.folder("first", at: place)
        let puts = Task.detached {
            defer { try? Data().write(to: root.appendingPathComponent("done")) }
            for round in 0..<500 {
                let work = root.appendingPathComponent("work-\(round)", isDirectory: true)
                try Self.folder("\(round)", at: work.appendingPathComponent("new", isDirectory: true))
                try work.appendingPathComponent("new", isDirectory: true).put(inPlaceOf: place)
            }
        }

        var missing = 0
        while !FileManager.default.fileExists(atPath: root.appendingPathComponent("done").path) {
            if access(place.path, F_OK) != 0 { missing += 1 }
        }

        try await puts.value
        XCTAssertEqual(missing, 0)
        XCTAssertEqual(try String(contentsOf: place.appendingPathComponent("file"), encoding: .utf8), "499")
    }

    func testAFolderPutInAPlaceThatHoldsNothingLandsThere() throws {
        let root = try temporaryFolder()
        let new = root.appendingPathComponent("new", isDirectory: true)
        try Self.folder("words", at: new)

        try new.put(inPlaceOf: root.appendingPathComponent("place", isDirectory: true))

        XCTAssertEqual(try String(contentsOf: root.appendingPathComponent("place/file"), encoding: .utf8), "words")
    }
}
