import XCTest
@testable import OpenspotCore

@MainActor
final class SpotChecksTests: XCTestCase {
    private final class Drawn: @unchecked Sendable {
        private let lock = NSLock()
        private var calls: [[String]] = []

        func add(_ arguments: [String]) { lock.withLock { calls.append(Array(arguments.dropLast())) } }
        var all: [[String]] { lock.withLock { calls } }
    }

    private var root: URL!
    private var places: AppPlaces!
    private let drawn = Drawn()

    override func setUp() async throws {
        root = try temporaryFolder()
        places = .test(in: root)
    }

    private func checks() -> SpotChecks {
        SpotChecks(places: places, callers: nil) { [drawn] in drawn.add($0); return nil }
    }

    private func write(_ body: String, toml: String = "title = 'Tea'\ndetail = 'Your tea'") throws {
        try "#!/bin/sh\n\(body)\n".writeScript(to: places.spots.url.appendingPathComponent("tea.spot/tea.sh"), toml: toml)
    }

    func testAChangedSpotIsCheckedAndDrawnAndTheCommandReadsIt() async throws {
        try write("printf 'item=a\\ntitle=A\\n'")
        let checks = checks()

        checks.take(["tea.spot"])
        let (check, folder) = try await KeptCheck.awaited(of: "tea", in: places)

        XCTAssertEqual(check.faults, [])
        XCTAssertEqual(check.pictures, ["tea-card.png", "tea-sheet.png"])
        XCTAssertEqual(Set(drawn.all), [["tea", "--card", "wide"], ["tea"]])
        XCTAssertEqual(check.text(in: folder), "No faults.\nPicture: \(folder.path)/tea-card.png\nPicture: \(folder.path)/tea-sheet.png\n")
    }

    func testTheCommandWaitsForTheCheckOfTheLastChangeAndAFaultDrawsNothing() async throws {
        try write("printf 'item=a\\ntitle=A\\n'")
        let checks = checks()
        checks.take(["tea.spot"])
        _ = try await KeptCheck.awaited(of: "tea", in: places)
        let count = drawn.all.count

        try write("echo broken", toml: "title = 'Tea'\nsize = 'huge'")
        checks.take(["tea.spot"])
        let (check, _) = try await KeptCheck.awaited(of: "tea", in: places)

        XCTAssertEqual(check.faults.count, 1)
        XCTAssertTrue(check.faults[0].contains("size"), check.faults[0])
        XCTAssertEqual(check.pictures, [])
        XCTAssertEqual(drawn.all.count, count)
    }

    func testAPictureThatCannotBeDrawnIsANoteAndNoFault() async throws {
        try write("printf 'item=a\\ntitle=A\\n'")
        let checks = SpotChecks(places: places, callers: nil) { $0.contains("--card") ? nil : "The sheet has no blocks." }

        checks.take(["tea.spot"])
        let (check, _) = try await KeptCheck.awaited(of: "tea", in: places)

        XCTAssertEqual(check.faults, [])
        XCTAssertEqual(check.notes, ["tea-sheet.png: The sheet has no blocks."])
        XCTAssertEqual(check.pictures, ["tea-card.png"])
    }

    func testAProgramThatIsNotExecutableIsAFault() async throws {
        try write("printf 'item=a\\ntitle=A\\n'", toml: "main = 'tea.sh'\ntitle = 'Tea'")
        try FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: places.spots.url.appendingPathComponent("tea.spot/tea.sh").path)
        let checks = checks()

        checks.take(["tea.spot"])
        let (check, _) = try await KeptCheck.awaited(of: "tea", in: places)

        XCTAssertEqual(check.faults, ["tea: Openspot found no program to run in tea.spot. Name it as main in its spot.toml, and make it executable with `chmod +x`."])
    }

    func testOnlyTheChangedSpotIsChecked() async throws {
        try write("printf 'item=a\\ntitle=A\\n'")
        try "#!/bin/sh\n".writeScript(to: places.spots.url.appendingPathComponent("bad.spot/bad.sh"), toml: "size = 'huge'")

        let checks = checks()

        checks.take(["tea.spot"])
        let (check, _) = try await KeptCheck.awaited(of: "tea", in: places)

        XCTAssertEqual(check.faults, [])
        XCTAssertNil(KeptCheck(writtenIn: places.check(of: "bad.spot")))
    }

    func testASpotThatNothingChecksEndsWithItsOwnCode() async throws {
        try write("echo")

        do {
            _ = try await KeptCheck.awaited(of: "tea", in: places, limit: 0)
            XCTFail("a check came from nowhere")
        } catch SpotError.failed(let code, let reason, _) {
            XCTAssertEqual(code, 5)
            XCTAssertTrue(reason.hasPrefix("Openspot has not checked tea."), reason)
        }
    }
}
