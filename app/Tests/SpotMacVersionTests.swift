import XCTest
@testable import OpenspotCore

@MainActor
final class SpotMacVersionTests: XCTestCase {
    private var root: URL!
    private var places: AppPlaces!

    private var spots: URL { root.appendingPathComponent("spots", isDirectory: true) }

    override func setUp() async throws {
        root = try temporaryFolder()
        places = .test(in: root)
    }

    private func needed(_ toml: String) throws -> String {
        let manifest = try Manifest.test(toml, main: "cups.sh")
        return manifest.neededMacOS.description
    }

    func testASpotNeedsTheVersionItNamesAndElse15OrTheOneItsCodeWasBuiltFor() throws {
        XCTAssertEqual(try needed("title = 'Cups'"), "15")
        XCTAssertEqual(try needed("macos = '26'"), "26")
        XCTAssertEqual(try needed("macos = '15.4'\nviews = ['cup.swift']"), "15.4")
        XCTAssertEqual(try needed("macos = '26.0'"), "26")
        XCTAssertEqual(try needed("views = ['cup.swift']"), "26")
        XCTAssertEqual(try needed("build = 'make'"), "26")
        XCTAssertEqual(try needed("macos = '14'"), "15")
    }

    func testTheSchemaAndTheParserAgreeOnEachVersion() throws {
        let schema = try SchemaRead(ManifestSchema.text)
        let cases = [("'26'", true), ("'15.4'", true), ("'Tahoe'", false), ("'26.1.2'", false), ("''", false), ("26", false), ("26.1", false), ("true", false), ("['26']", false)]
        for (value, isTaken) in cases {
            let toml = "main = 'cups.sh'\nmacos = \(value)\n"
            XCTAssertEqual(Manifest(text: toml, folder: "cups.spot").fault == nil, isTaken, value)
            XCTAssertEqual(try schema.faults(in: toml).isEmpty, isTaken, value)
        }
        XCTAssertEqual(Manifest(text: "macos = 26", folder: "cups.spot").fault, "spot.toml: macos takes a version of macOS, such as macos = \"26\".")
    }

    func testVersionsCompareByNumberNotByLetter() throws {
        XCTAssertLessThan(try XCTUnwrap(MacVersion("15.10")), try XCTUnwrap(MacVersion("26")))
        XCTAssertLessThan(try XCTUnwrap(MacVersion("15.4")), try XCTUnwrap(MacVersion("15.10")))
        XCTAssertGreaterThan(try XCTUnwrap(MacVersion("100")), try XCTUnwrap(MacVersion("26")))
    }

    func testASpotForANewerMacSaysSoInPlaceOfItsRun() async throws {
        let mark = root.appendingPathComponent("ran")
        try "#!/bin/sh\ntouch '\(mark.path)'\n".writeScript(to: spots.appendingPathComponent("cups.spot/cups.sh"), toml: "title = 'Cups'\nmacos = '99'")
        let spot = try XCTUnwrap(SpotsFolder(url: spots).scan().scripts.first)

        do {
            _ = try await SpotRuns().answer(of: spot, "show")
            XCTFail("it ran")
        } catch {
            XCTAssertEqual(SpotError.reason(of: error), "Cups needs macOS 99, and this Mac has macOS \(MacVersion.thisMac).")
        }
        XCTAssertFalse(FileManager.default.fileExists(atPath: mark.path))
    }

    func testAnAddOfASpotForANewerMacAddsNothing() async throws {
        let source = root.appendingPathComponent("from/cups.spot", isDirectory: true)
        try "#!/bin/sh\n".writeScript(to: source.appendingPathComponent("cups.sh"), toml: "title = 'Cups'\nmacos = '99'")
        let api = CommandAPI(mac: Mac(), places: places, app: FakeRunningApp())

        let answer = await (try XCTUnwrap(api.work(for: CommandRequest(arguments: ["spot", "add", source.path, "--yes"], folder: root.path))))()

        XCTAssertEqual(answer.code, 1)
        XCTAssertEqual(answer.errors, "Cups needs macOS 99, and this Mac has macOS \(MacVersion.thisMac). Openspot changed nothing.\n")
        XCTAssertFalse(FileManager.default.fileExists(atPath: spots.appendingPathComponent("cups.spot").path))
    }

    func testTheStoreOffersNoGetForASpotForANewerMac() throws {
        try "#!/bin/sh\n".writeScript(to: spots.appendingPathComponent("cups.spot/cups.sh"), toml: "title = 'Cups'\nmacos = '99'")
        try "#!/bin/sh\n".writeScript(to: spots.appendingPathComponent("tea.spot/tea.sh"), toml: "title = 'Tea'")
        let scripts = try SpotsFolder(url: spots).scan().scripts
        let cups = HubStoreSpot(try XCTUnwrap(scripts.first { $0.id == "cups" }))
        var installed = cups
        installed.isInstalled = true

        XCTAssertEqual(cups.offer?.title, "Needs macOS 99")
        XCTAssertEqual(cups.mark.title, "Needs macOS 99")
        XCTAssertEqual(installed.offer, .openInSpots)
        XCTAssertEqual(HubStoreSpot(try XCTUnwrap(scripts.first { $0.id == "tea" })).offer, .get)
    }

    private func targets(of toml: String) async throws -> String {
        let log = root.appendingPathComponent("targets")
        try? FileManager.default.removeItem(at: log)
        let tools = try FakeViewTools(folder: root).write(compiler: "echo \"$*\" | sed -n 's/.*-target \\([^ ]*\\).*/\\1/p' >> '\(log.path)'\n" + FakeViewTools.writes)
        let cups = spots.appendingPathComponent("cups.spot", isDirectory: true)
        try "#!/bin/sh\n".writeScript(to: cups.appendingPathComponent("cups.sh"), toml: toml)
        try Data("struct SpotView {}".utf8).write(to: cups.appendingPathComponent("cup.swift"))
        _ = try await ViewLibrary(cache: root.appendingPathComponent("cache"), tools: tools).library(of: cups.appendingPathComponent("cup.swift"))
        return ((try? String(contentsOf: log, encoding: .utf8)) ?? "").split(separator: "-").last.map { $0.trimmingCharacters(in: .newlines) } ?? ""
    }

    func testAViewIsBuiltForTheVersionItsSpotNamesAndAgainWhenThatChanges() async throws {
        let undeclared = try await targets(of: "views = ['cup.swift']")
        let older = try await targets(of: "views = ['cup.swift']\nmacos = '15'")
        let newer = try await targets(of: "views = ['cup.swift']\nmacos = '27'")

        XCTAssertEqual([undeclared, older, newer], ["macos26", "macos15", "macos27"])
    }

    func testAViewThatCallsANewerMacWithNoGuardFailsToBuild() async throws {
        let cups = spots.appendingPathComponent("cups.spot", isDirectory: true)
        try "#!/bin/sh\n".writeScript(to: cups.appendingPathComponent("cups.sh"), toml: "views = ['cup.swift']\nmacos = '15'")
        try Data("import SwiftUI\nstruct SpotView: View {\n    let spot: SpotInput\n    var body: some View { Text(\"a\").glassEffect() }\n}\n".utf8).write(to: cups.appendingPathComponent("cup.swift"))

        do {
            _ = try await ViewLibrary(cache: root.appendingPathComponent("cache")).library(of: cups.appendingPathComponent("cup.swift"))
            XCTFail("it built")
        } catch {
            XCTAssertTrue(SpotError.reason(of: error).contains("only available in macOS 26.0 or newer"), SpotError.reason(of: error))
        }
    }

    func testAViewBesideItsSourceIsBuiltAgainWhenOnlyTheVersionChanges() async throws {
        let cups = spots.appendingPathComponent("cups.spot", isDirectory: true)
        let views = ViewLibrary(cache: root.appendingPathComponent("cache"), tools: try FakeViewTools(folder: root).write())
        func built(_ toml: String) async throws -> [String] {
            try "#!/bin/sh\n".writeScript(to: cups.appendingPathComponent("cups.sh"), toml: "views = ['cup.swift']\n" + toml)
            try Data("struct SpotView {}".utf8).write(to: cups.appendingPathComponent("cup.swift"))
            _ = try await views.buildViews(under: spots)
            return try FileManager.default.contentsOfDirectory(atPath: cups.path).filter(ViewLibrary.isLibrary)
        }

        let undeclared = try await built("")
        let same = try await built("macos = '26'")
        let older = try await built("macos = '15'")

        XCTAssertEqual(undeclared.count, 1)
        XCTAssertEqual(same, undeclared)
        XCTAssertEqual(older.count, 1)
        XCTAssertNotEqual(older, undeclared)
        XCTAssertEqual(FakeViewTools(folder: root).count("compiles"), 2)
    }

    func testEachFileThatNamesTheOldestMacNamesTheOneOfCore() throws {
        let places = [
            ("app/project.yml", #"(?m)^    macOS: "([0-9.]+)""#, 1),
            ("app/project.yml", #"LSMinimumSystemVersion: "([0-9.]+)""#, 2),
            ("scripts/appcast.sh", #"minimumSystemVersion>([0-9.]+)<"#, 1),
            ("scripts/search-bench.sh", #"\.macOS\("([0-9.]+)"\)"#, 1)
        ]
        for (path, pattern, count) in places {
            let text = try String(contentsOf: Repo.root.appendingPathComponent(path), encoding: .utf8)
            let found = try NSRegularExpression(pattern: pattern).matches(in: text, range: NSRange(text.startIndex..., in: text)).compactMap { match in
                Range(match.range(at: 1), in: text).flatMap { MacVersion(String(text[$0])) }
            }
            XCTAssertEqual(found, Array(repeating: .oldest, count: count), path)
        }
    }

    private func program(_ versions: [UInt32]) -> Data {
        func words(_ values: [UInt32], big: Bool = false) -> Data {
            values.reduce(into: Data()) { data, value in withUnsafeBytes(of: big ? value.bigEndian : value.littleEndian) { data.append(contentsOf: $0) } }
        }
        let slices = versions.enumerated().map { index, version in
            words([0xfeed_facf, index == 0 ? MachProgram.arm64 : MachProgram.x86_64, 0, 2, 1, 24, 0, 0, 0x32, 24, 1, version << 16, 27 << 16, 0])
        }
        let size = 4096
        let table = slices.enumerated().flatMap { index, slice -> [UInt32] in [index == 0 ? MachProgram.arm64 : MachProgram.x86_64, 0, UInt32(size * (index + 1)), UInt32(slice.count), 12] }
        var file = words([0xcafe_babe, UInt32(slices.count)] + table, big: true)
        for (index, slice) in slices.enumerated() {
            file.append(Data(count: size * (index + 1) - file.count))
            file.append(slice)
        }
        return file
    }

    func testAProgramNeedsTheNewestVersionOfItsParts() {
        XCTAssertEqual(MachProgram(program([15, 26]))?.macOS?.description, "26")
        XCTAssertEqual(MachProgram(program([15, 15]))?.isUniversal, true)
        XCTAssertNil(MachProgram(Data("#!/bin/sh\n".utf8)))
    }

    private func fault(_ toml: String, _ versions: [UInt32]) throws -> String? {
        let file = root.appendingPathComponent("cups")
        try program(versions).write(to: file)
        return SpotProgram(contentsOf: file, name: "Cups", manifest: Manifest(text: "main = 'cups'\nbuild = 'make'\n" + toml, folder: "cups.spot"))?.fault
    }

    func testTheCheckRefusesAProgramThatNeedsANewerMacThanItsSpotNames() throws {
        XCTAssertNil(try fault("macos = '15'", [15, 15]))
        XCTAssertNil(try fault("", [26, 26]))
        XCTAssertEqual(try fault("macos = '15'", [26, 26]), "The program cups of Cups needs macOS 26, and its spot.toml says macos = \"15\". Build it for macOS 15, such as with -target arm64-apple-macos15, or write macos = \"26\".")
        XCTAssertEqual(try fault("", [27, 27]), "The program cups of Cups needs macOS 27, and its spot.toml doesn't say so. Write macos = \"27\", or build it for an older macOS, such as with -target arm64-apple-macos15.")
    }
}
