import XCTest
@testable import OpenspotCore

final class SpotRevisionTests: XCTestCase {
    private var root: URL!

    override func setUpWithError() throws {
        root = try temporaryFolder()
        try "#!/bin/sh\n".writeScript(to: clock.appendingPathComponent("clock.sh"), toml: "title = 'Clock'")
        try touch(clock.appendingPathComponent("spot.toml"), at: "2031-11-25T10:31:40Z")
    }

    private var clock: URL { root.appendingPathComponent("clock.spot", isDirectory: true) }

    private func date(_ text: String) throws -> Date {
        try XCTUnwrap(ISO8601DateFormatter().date(from: text))
    }

    private func touch(_ file: URL, at text: String) throws {
        try FileManager.default.setAttributes([.modificationDate: try date(text)], ofItemAtPath: file.path)
    }

    private func write(_ text: String, to path: String) throws {
        let file = clock.appendingPathComponent(path)
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try text.write(to: file, atomically: true, encoding: .utf8)
        try touch(file, at: "2026-11-20T09:00:00Z")
    }

    func testARevisionIsTheMinuteOfItsNewestFileThenAShortHashOfItsFiles() throws {
        let version = try SpotRevision(of: clock)

        XCTAssertTrue(version.text.hasPrefix("2031-11-25T10:31Z-"), version.text)
        XCTAssertEqual(version.hash.count, 7)
        XCTAssertEqual(SpotRevision(text: version.text), version)
    }

    func testVersionsSortByTime() throws {
        let early = try XCTUnwrap(SpotRevision(text: "2026-11-03T08:00Z-fffffff"))
        let late = try XCTUnwrap(SpotRevision(text: "2026-11-25T10:31Z-0000000"))

        XCTAssertLessThan(early, late)
        XCTAssertTrue(late.isNewer(than: early))
        XCTAssertFalse(early.isNewer(than: late))
        XCTAssertFalse(late.isNewer(than: late))
    }

    func testTheHashLeavesOutWhatAShareLeavesOut() throws {
        let before = try SpotRevision(of: clock).hash

        try write("x", to: ".DS_Store")
        try write("x", to: "tests/run.sh")
        try write("x", to: "clock.0123.program")

        XCTAssertEqual(try SpotRevision(of: clock).hash, before)
        try write("more", to: "readme.md")
        XCTAssertNotEqual(try SpotRevision(of: clock).hash, before)
    }

    func testACopyUnderAnotherIDHasTheHashOfItsSource() throws {
        let other = root.appendingPathComponent("clock-2.spot", isDirectory: true)
        try FileManager.default.copyItem(at: clock, to: other)
        try FileManager.default.moveItem(at: other.appendingPathComponent("clock.sh"), to: other.appendingPathComponent("clock-2.sh"))

        XCTAssertEqual(try SpotRevision.hash(of: other), try SpotRevision(of: clock).hash)
    }

    func testASignedSpotTakesTheDateOfItsLastRelease() throws {
        let files = [SpotPackage.File(path: "cups.spot/cups.sh", isExecutable: true, contents: Data("#!/bin/sh\n".utf8))]
        let words = "abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon about".split(separator: " ").map(String.init)
        let package = try SpotPackage(files: files)
        let proof = try package.signed(spot: "c1", over: nil, by: AccountChain.derive(from: words, through: 0), key: AccountKey(words: words), handle: nil, at: try date("2026-11-03T12:00:00Z"))
        try package.proving(proof, blob: { _ in nil }).write(to: root)

        XCTAssertTrue(try SpotRevision(of: root.appendingPathComponent("cups.spot")).text.hasPrefix("2026-11-03T12:00Z-"))

        try "#!/bin/sh\necho edited\n".write(to: root.appendingPathComponent("cups.spot/cups.sh"), atomically: true, encoding: .utf8)
        XCTAssertFalse(try SpotRevision(of: root.appendingPathComponent("cups.spot")).text.hasPrefix("2026-11-03T12:00Z-"))
    }

    func testThePersonReadsAVersionAsADay() throws {
        let version = try XCTUnwrap(SpotRevision(text: "2026-11-03T12:00Z-a1b2c3d"))

        XCTAssertEqual(version.day(now: try date("2026-11-25T12:00:00Z")), "3 Nov")
        XCTAssertEqual(version.day(now: try date("2027-01-02T12:00:00Z")), "3 Nov 2026")
    }

    func testALockWrittenBeforeTheRevisionKeepsItsRevisionAndWritesItAsARevision() async throws {
        let lock = SpotLock(url: root.appendingPathComponent("spots.lock"))
        try Data(#"[{"source":"/s/clock.spot","paths":["clock.spot"],"uses":[],"canDo":[],"version":"2026-11-03T12:00Z-a1b2c3d"}]"#.utf8).write(to: lock.url)

        XCTAssertEqual(try lock.entries().first?.revision, "2026-11-03T12:00Z-a1b2c3d")
        _ = try await lock.allow(.network, for: "clock")
        XCTAssertEqual(try lock.entries().first?.revision, "2026-11-03T12:00Z-a1b2c3d")
        XCTAssertFalse(try String(contentsOf: lock.url, encoding: .utf8).contains("\"version\""))
    }
}
