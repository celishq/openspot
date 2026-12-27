import XCTest
@testable import OpenspotCore

final class ViewBuildsTests: XCTestCase {
    private var folder: URL!
    private let view = "import SwiftUI\n\nstruct SpotView: View {\n    let spot: SpotInput\n    var body: some View { Text(\"cups\") }\n}\n"

    override func setUpWithError() throws {
        folder = try temporaryFolder()
    }

    private func builds(selector: String = "exit 0", compiler: String) throws -> ViewBuilds {
        ViewBuilds(library: ViewLibrary(cache: folder.appendingPathComponent("cache"), tools: try FakeViewTools(folder: folder).write(selector: selector, compiler: compiler)), places: [folder])
    }

    private let writes = FakeViewTools.writes
    private let breaks = "echo 'cups.swift:5:1: error: expected a view' >&2; exit 1"

    private func count(_ name: String) -> Int {
        FakeViewTools(folder: folder).count(name)
    }

    private func source(_ text: String? = nil) throws -> URL {
        let url = folder.appendingPathComponent("cups.swift")
        try Data((text ?? view).utf8).write(to: url)
        return url
    }

    private func fault(of builds: ViewBuilds, _ source: URL) async -> String? {
        do {
            _ = try await builds.library(of: source)
            return nil
        } catch {
            return (error as? SpotError)?.reason
        }
    }

    func testAViewOutsideItsPlacesIsRefusedEvenWhenItComesBuilt() async throws {
        let spots = folder.appendingPathComponent("spots")
        let staged = folder.appendingPathComponent("spots-opened/cups.spot/cups.swift")
        try FileManager.default.createDirectory(at: staged.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(view.utf8).write(to: staged)
        try Data("built".utf8).write(to: URL(fileURLWithPath: ViewSource(path: staged.path, text: Data(view.utf8)).libraryPath))
        let builds = ViewBuilds(library: ViewLibrary(cache: folder.appendingPathComponent("cache")), places: [spots])

        let outside = await fault(of: builds, staged)
        let climbing = await fault(of: builds, spots.appendingPathComponent("../spots-opened/cups.spot/cups.swift"))

        XCTAssertEqual(outside, ViewBuilds.placeFault)
        XCTAssertEqual(climbing, ViewBuilds.placeFault)
    }

    func testAViewInItsPlacesLoads() async throws {
        let source = try source()
        let carried = URL(fileURLWithPath: ViewSource(path: source.path, text: Data(view.utf8)).libraryPath)
        try Data("built".utf8).write(to: carried)
        let library = ViewLibrary(cache: folder.appendingPathComponent("cache"))

        let inFolder = try await ViewBuilds(library: library, places: [folder], trusted: [folder]).library(of: source)
        let named = try await ViewBuilds(library: library, places: [source], trusted: [source]).library(of: source)

        XCTAssertEqual(inFolder, carried)
        XCTAssertEqual(named, carried)
    }

    func testAnAuthorsBuiltViewIsBuiltAgainFromItsSourceWhereTheToolsAre() async throws {
        let builds = try builds(compiler: writes)
        let source = try source()
        let carried = URL(fileURLWithPath: ViewSource(path: source.path, text: Data(view.utf8)).libraryPath)
        try Data("carried".utf8).write(to: carried)

        let library = try await builds.library(of: source)

        XCTAssertNotEqual(library, carried)
        XCTAssertEqual(try String(contentsOf: library, encoding: .utf8), "built")
        XCTAssertEqual(count("compiles"), 1)
    }

    func testAnAuthorsBuiltViewLoadsWhereNoToolsAre() async throws {
        let builds = try builds(selector: "exit 2", compiler: writes)
        let source = try source()
        let carried = URL(fileURLWithPath: ViewSource(path: source.path, text: Data(view.utf8)).libraryPath)
        try Data("carried".utf8).write(to: carried)

        let first = try await builds.library(of: source)
        let again = try await builds.library(of: source)

        XCTAssertEqual(first, carried)
        XCTAssertEqual(again, carried)
        XCTAssertEqual(count("compiles"), 0)
    }

    func testAViewThatDoesNotCompileStartsNoProcessWhenItIsAskedForAgain() async throws {
        let builds = try builds(compiler: breaks)
        let source = try source()

        let first = await fault(of: builds, source)
        let second = await fault(of: builds, source)

        XCTAssertEqual(first, "This view does not compile. cups.swift:5:1: error: expected a view")
        XCTAssertEqual(second, first)
        XCTAssertEqual(count("asks"), 1)
        XCTAssertEqual(count("compiles"), 1)
    }

    func testABrokenViewIsBuiltAgainOnceItsSourceChanges() async throws {
        let builds = try builds(compiler: breaks)
        _ = await fault(of: builds, try source())

        _ = await fault(of: builds, try source(view + "\n"))

        XCTAssertEqual(count("compiles"), 2)
    }

    func testTwoAsksForOneViewAtOnceShareOneBuild() async throws {
        let gate = folder.appendingPathComponent("gate").path
        let builds = try builds(compiler: "while [ ! -e '\(gate)' ]; do /bin/sleep 0.01; done\n\(writes)")
        let source = try source()

        async let first = builds.library(of: source)
        async let second = builds.library(of: source)
        try await wait("the first build to start") { self.count("compiles") >= 1 }
        FileManager.default.createFile(atPath: gate, contents: nil)
        let libraries = try await [first, second]

        XCTAssertEqual(libraries[0], libraries[1])
        XCTAssertEqual(count("compiles"), 1)
    }

    func testAFailureThatDoesNotNameTheSourceIsBuiltAgain() async throws {
        let builds = try builds(compiler: "echo 'error: you have not agreed to the Xcode license' >&2; exit 1")
        let source = try source()

        _ = await fault(of: builds, source)
        _ = await fault(of: builds, source)

        XCTAssertEqual(count("compiles"), 2)
    }

    func testAMacWithNoDeveloperToolsStartsNoProcessWhenAViewIsAskedForAgain() async throws {
        let builds = try builds(selector: "exit 1", compiler: writes)
        let source = try source()

        let first = await fault(of: builds, source)
        let second = await fault(of: builds, source)
        let other = await fault(of: builds, try self.source(view + "\n"))

        XCTAssertEqual(first, "To draw a view, install the Command Line Tools: xcode-select --install")
        XCTAssertEqual(second, first)
        XCTAssertEqual(other, first)
        XCTAssertEqual(count("asks"), 1)
    }

    func testAViewThatWasBuiltBeforeIsFoundOnAMacWithNoDeveloperTools() async throws {
        let source = try source()
        let built = try await builds(compiler: writes).library(of: source)
        let builds = try builds(selector: "exit 1", compiler: writes)
        _ = await fault(of: builds, try self.source(view + "\n"))

        let found = try await builds.library(of: try self.source())

        XCTAssertEqual(found, built)
    }

    func testABuiltViewSaysWhetherItsSourceReadsIsShownOrTheSelection() async throws {
        let builds = try builds(compiler: writes)
        let plain = try await builds.built(of: try source())

        for (read, text) in [(ViewReads.shown, "Text(spot.isShown ? \"cups\" : \"\")"), (.selection, "Text(spot.selection ?? \"cups\")")] {
            let reading = try await builds.built(of: try source(view.replacingOccurrences(of: "Text(\"cups\")", with: text)))

            XCTAssertFalse(plain.reads.contains(read), text)
            XCTAssertTrue(reading.reads.contains(read), text)
            XCTAssertNotEqual(plain.library, reading.library, text)
        }
    }

    func testOnlyTheLatestFaultsAreKept() async throws {
        let builds = try builds(compiler: breaks)
        for index in 0...ViewBuilds.faultLimit {
            _ = await fault(of: builds, try source(view + String(repeating: "\n", count: index)))
        }
        let kept = await builds.faultCount
        XCTAssertEqual(kept, ViewBuilds.faultLimit)

        _ = await fault(of: builds, try source(view))

        XCTAssertEqual(count("compiles"), ViewBuilds.faultLimit + 2)
    }
}
