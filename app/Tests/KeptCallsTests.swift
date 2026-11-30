import XCTest
@testable import OpenspotCore

final class KeptCallsTests: XCTestCase {
    private var script: URL!
    private var spot: Spot!

    override func setUp() async throws {
        let folder = try temporaryFolder()
        script = folder.spotFile("film", extension: "swift")
        try "openspot screen shot\n".writeScript(to: script, toml: "")
        let parts = script.deletingLastPathComponent().appendingPathComponent("film", isDirectory: true)
        try FileManager.default.createDirectory(at: parts, withIntermediateDirectories: true)
        try "openspot clipboard copy\n".write(to: parts.appendingPathComponent("Copy.swift"), atomically: true, encoding: .utf8)
        spot = Spot(id: "film", name: "Film", url: script, dataName: "film", sources: ["film"])
    }

    func testASpotReadAgainUnchangedParsesNoFileAndAChangedOrNewSourceIsRead() throws {
        let calls = KeptCalls()

        XCTAssertEqual(calls.read(spot), [["screen", "shot"], ["clipboard", "copy"]])
        XCTAssertEqual(calls.parses, 2)
        XCTAssertEqual(calls.read(spot), [["screen", "shot"], ["clipboard", "copy"]])
        XCTAssertEqual(calls.parses, 2)

        let parts = script.deletingLastPathComponent().appendingPathComponent("film", isDirectory: true)
        try "openspot calendar events\n".write(to: parts.appendingPathComponent("Events.swift"), atomically: true, encoding: .utf8)
        try "openspot clipboard copy\nopenspot color pick\n".write(to: parts.appendingPathComponent("Copy.swift"), atomically: true, encoding: .utf8)

        XCTAssertEqual(calls.read(spot), [["screen", "shot"], ["clipboard", "copy"], ["color", "pick"], ["calendar", "events"]])
        XCTAssertEqual(calls.parses, 4)
    }

    func testSpotsReadAtOnceParseEachFileOnce() async throws {
        let calls = KeptCalls()
        let spot = spot!

        await withTaskGroup(of: Void.self) { group in
            for _ in 0..<8 { group.addTask { _ = calls.read(spot) } }
        }

        XCTAssertEqual(calls.parses, 2)
    }
}
