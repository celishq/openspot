import XCTest
@testable import OpenspotCore

final class AccountFolderTests: XCTestCase {
    private let words = "abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon about".split(separator: " ").map(String.init)

    override func setUp() {
        FakeWeb.answers.withLock { $0 = [:] }
        FakeWeb.asked.withLock { $0 = [] }
    }

    func testEachAccountKeepsItsChopItsProofsAndItsHandleInOneFolderAndBlobsAreShared() async throws {
        let config = try temporaryFolder()
        let places = AppPlaces(environment: ["OPENSPOT_CONFIG": config.path], home: config, defaults: UserDefaults(suiteName: UUID().uuidString) ?? .standard)
        let package = try SpotPackage(naming: [.init(path: "cups.spot/cups.sh", isExecutable: true, contents: Data("#!/bin/sh\n".utf8))])
        let proof = try XCTUnwrap(try package.proven(spot: "c1").proof)
        let account = proof.owner.id
        let entry = "{\"names\":{\"tester\":\"\(proof.owner.current)\"},\"accounts\":{\"tester\":[\(proof.owner.events.map(\.line).joined(separator: ","))]}}"
        FakeWeb.answers.withLock { $0["https://handles.test/.well-known/nostr.json?name=tester"] = .init(status: 200, body: Data(entry.utf8), headers: [:]) }

        try places.proofs.keep(proof)
        try places.proofs.keepBlobs(package.files.map(\.contents))
        await places.knownHandles.refresh(account, handle: "tester@handles.test", from: [HandleRegistry(domain: "handles.test", fetch: Fetch(configuration: FakeWeb.configuration))])

        let folder = config.appendingPathComponent("accounts/\(account)")
        XCTAssertEqual(places.chop(of: account).url.path, folder.appendingPathComponent("chop").path)
        XCTAssertTrue(FileManager.default.fileExists(atPath: folder.appendingPathComponent("spots/c1.jsonl").path))
        XCTAssertEqual(try String(contentsOf: folder.appendingPathComponent("handle"), encoding: .utf8), "tester@handles.test")
        XCTAssertTrue(FileManager.default.fileExists(atPath: config.appendingPathComponent("blobs/\(BLAKE3.name(of: Data("#!/bin/sh\n".utf8)))").path))
        XCTAssertEqual(places.proofs.read(spot: "c1"), [proof])
        XCTAssertEqual(places.proofs.read(of: account), [proof])
        XCTAssertEqual(places.knownHandles.read(account), "tester@handles.test")
    }
}
