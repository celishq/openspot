import XCTest
@testable import OpenspotCore

final class SpotPageFileTests: XCTestCase {
    private var folder: URL!

    override func setUp() async throws {
        folder = try temporaryFolder()
    }

    private func cups(_ toml: String = "title = 'Cups'\ndetail = 'Counts cups'") throws -> URL {
        let spot = folder.appendingPathComponent("cups.spot", isDirectory: true)
        try "#!/bin/sh\necho ran >'\(folder.path)/ran'\n".writeScript(to: spot.appendingPathComponent("cups.sh"), toml: toml)
        try Data("# Cups\n\nCounts your cups.\n".utf8).write(to: spot.appendingPathComponent(Readme.name))
        try FileManager.default.createDirectory(at: spot.appendingPathComponent(SpotSample.folderName), withIntermediateDirectories: true)
        try Data("frame=\nclass=gap-inner\n\nliquid=glass\nclass=hidden card:flex\n".utf8).write(to: spot.appendingPathComponent("samples/1-full.frame"))
        return spot
    }

    private func read(_ url: URL) throws -> SpotPage {
        try SpotPage(reading: url, stagedIn: folder.appendingPathComponent("staged-\(UUID().uuidString)", isDirectory: true))
    }

    private func zipped(_ spot: URL) throws -> URL {
        let file = folder.appendingPathComponent("From a friend.spot")
        try SpotPackage(contentsOf: spot).zip(to: file)
        return file
    }

    func testASignedFileShowsWhatItHoldsAndWhoSignedItAndRunsNothing() throws {
        let spot = try cups("title = 'Cups'\ndetail = 'Counts cups'\nviews = ['liquid.swift']\nuses = { clipboard = '' }")
        try Data("import SwiftUI\n".utf8).write(to: spot.appendingPathComponent("liquid.swift"))
        try spot.signSpot()

        let page = try read(try zipped(spot))

        XCTAssertEqual(page.spot.name, "Cups")
        XCTAssertEqual(page.spot.subtitle, "Counts cups")
        XCTAssertEqual(page.history.version, 1)
        XCTAssertEqual(page.signer?.hasPrefix("@tester·"), true)
        XCTAssertEqual(page.sentences.map(\.words), ["Can do everything you can. Use it only if you trust its author.", "Copies to your clipboard", "Draws with its own code, outside the sandbox", "Runs only when you use it"])
        XCTAssertEqual(page.shown.count, 1)
        XCTAssertEqual(page.samples.card.state.face, .empty)
        XCTAssertTrue(page.samples.hidesView(of: "1-full.frame"))
        XCTAssertFalse(FileManager.default.fileExists(atPath: folder.appendingPathComponent("ran").path))
    }

    func testAFileNoOneSignedSaysSo() throws {
        let page = try read(try zipped(try cups()))

        XCTAssertFalse(page.history.isSigned)
        XCTAssertNil(page.signer)
    }

    func testAFileThatChangedAfterItWasSignedIsRefusedButYourOwnFolderShowsAsUnsigned() throws {
        let spot = try cups()
        try spot.signSpot()
        try Data("# Mugs\n".utf8).write(to: spot.appendingPathComponent(Readme.name))

        XCTAssertThrowsError(try read(try zipped(spot))) { XCTAssertEqual(($0 as? SpotError)?.reason, "readme.md changed after the spot was signed.") }
        let page = try read(spot)
        XCTAssertEqual(page.spot.name, "Cups")
        XCTAssertFalse(page.history.isSigned)
    }

    func testItNamesABoundSpotWithNoWordOnWhetherYouHaveIt() throws {
        let page = try read(try cups("title = 'Cups'\n\n[bindings]\ntimer = { spot = 'timer' }"))

        XCTAssertEqual(page.sentences.filter { $0.words.hasPrefix("Calls the spot") }.map(\.words).allSatisfy { !$0.contains("installed") }, true)
        XCTAssertTrue(page.sentences.contains { $0.words.hasPrefix("Calls the spot") }, "\(page.sentences.map(\.words))")
    }
}
