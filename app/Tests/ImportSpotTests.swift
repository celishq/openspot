import XCTest
@testable import OpenspotCore

final class ImportSpotTests: BuiltInCase {
    private var given: URL!

    override func setUp() async throws {
        try await super.setUp()
        given = root.appendingPathComponent("given/team")
        try signed("clock", "Clock", in: given)
        try signed("notes", "Notes", in: given.appendingPathComponent("deep"))
    }

    private func signed(_ name: String, _ title: String, in folder: URL) throws {
        let package = try SpotPackage(naming: [
            .init(path: "\(name).spot/\(name).sh", isExecutable: true, contents: Data("#!/bin/sh\n".utf8)),
            .init(path: "\(name).spot/spot.toml", isExecutable: false, contents: Data("title = '\(title)'\n".utf8))
        ])
        let words = DemoAccount.alice.phrase.split(separator: " ").map(String.init)
        let proof = try package.signed(spot: name, over: nil, by: AccountChain.derive(from: words, through: 0), key: AccountKey(words: words), handle: "alice")
        try package.proving(proof, blob: { _ in nil }).add(to: folder)
    }

    private var importer: Spot {
        get throws {
            try spot("import")
        }
    }

    func testItsPageAsksForAFolderOrALink() async throws {
        let page = try await importer.items(timeout: 60)

        XCTAssertEqual(page.fields.map { $0.block.value("field") }, ["from"])
        XCTAssertEqual(page.items.map(\.run), [])
    }

    func testAFolderOpensTheReviewOfItsSpotsInTheStoreAndInstallsNothing() async throws {
        _ = try? await importer.answer("look", input: "input.from=\(given.path)\n", timeout: 60)

        let opened = await app.opened
        XCTAssertEqual(opened, ["store source \(given.path)"])
        XCTAssertFalse(FileManager.default.fileExists(atPath: spots.appendingPathComponent("clock.spot").path))
    }
}
