import XCTest
@testable import OpenspotCore

@MainActor
final class SpotReportsTests: XCTestCase {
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

    private func reports() -> SpotReports {
        SpotReports(places: places, callers: nil) { [drawn] in drawn.add($0); return nil }
    }

    private func write(_ body: String, toml: String = "title = 'Tea'\ndetail = 'Your tea'") throws {
        try "#!/bin/sh\n\(body)\n".writeScript(to: places.spots.url.appendingPathComponent("tea.spot/tea.sh"), toml: toml)
    }

    func testAChangedSpotIsCheckedAndDrawnAndTheCommandReadsIt() async throws {
        try write("printf 'item=a\\ntitle=A\\n'")
        let reports = reports()

        reports.take(["tea.spot"])
        let (report, folder) = try await CheckCall.report(of: "tea", in: places)

        XCTAssertEqual(report.faults, [])
        XCTAssertEqual(report.pictures, ["tea-card.png", "tea-sheet.png"])
        XCTAssertEqual(Set(drawn.all), [["tea", "--card", "wide"], ["tea"]])
        XCTAssertEqual(report.text(in: folder), "No faults.\nPicture: \(folder.path)/tea-card.png\nPicture: \(folder.path)/tea-sheet.png\n")
    }

    func testTheCommandWaitsForTheCheckOfTheLastChangeAndAFaultDrawsNothing() async throws {
        try write("printf 'item=a\\ntitle=A\\n'")
        let reports = reports()
        reports.take(["tea.spot"])
        _ = try await CheckCall.report(of: "tea", in: places)
        let count = drawn.all.count

        try write("echo broken", toml: "title = 'Tea'\nsize = 'huge'")
        reports.take(["tea.spot"])
        let (report, _) = try await CheckCall.report(of: "tea", in: places)

        XCTAssertEqual(report.faults.count, 1)
        XCTAssertTrue(report.faults[0].contains("size"), report.faults[0])
        XCTAssertEqual(report.pictures, [])
        XCTAssertEqual(drawn.all.count, count)
    }

    func testAPictureThatCannotBeDrawnIsANoteAndNoFault() async throws {
        try write("printf 'item=a\\ntitle=A\\n'")
        let reports = SpotReports(places: places, callers: nil) { $0.contains("--card") ? nil : "The sheet has no blocks." }

        reports.take(["tea.spot"])
        let (report, _) = try await CheckCall.report(of: "tea", in: places)

        XCTAssertEqual(report.faults, [])
        XCTAssertEqual(report.notes, ["tea-sheet.png: The sheet has no blocks."])
        XCTAssertEqual(report.pictures, ["tea-card.png"])
    }

    func testAProgramThatIsNotExecutableIsAFault() async throws {
        try write("printf 'item=a\\ntitle=A\\n'", toml: "main = 'tea.sh'\ntitle = 'Tea'")
        try FileManager.default.setAttributes([.posixPermissions: 0o644], ofItemAtPath: places.spots.url.appendingPathComponent("tea.spot/tea.sh").path)
        let reports = reports()

        reports.take(["tea.spot"])
        let (report, _) = try await CheckCall.report(of: "tea", in: places)

        XCTAssertEqual(report.faults, ["tea: Openspot found no program to run in tea.spot. Name it as main in its spot.toml, and make it executable with `chmod +x`."])
    }

    func testOnlyTheChangedSpotIsChecked() async throws {
        try write("printf 'item=a\\ntitle=A\\n'")
        try "#!/bin/sh\n".writeScript(to: places.spots.url.appendingPathComponent("bad.spot/bad.sh"), toml: "size = 'huge'")

        let reports = reports()

        reports.take(["tea.spot"])
        let (report, _) = try await CheckCall.report(of: "tea", in: places)

        XCTAssertEqual(report.faults, [])
        XCTAssertNil(SpotReport(writtenIn: SpotReport.folder(of: "bad", in: places)))
    }

    func testASpotThatNothingChecksEndsWithItsOwnCode() async throws {
        try write("echo")

        do {
            _ = try await CheckCall.report(of: "tea", in: places, limit: 0)
            XCTFail("a report came from nowhere")
        } catch SpotError.failed(let code, let reason, _) {
            XCTAssertEqual(code, 5)
            XCTAssertTrue(reason.hasPrefix("Openspot has not checked tea."), reason)
        }
    }
}
