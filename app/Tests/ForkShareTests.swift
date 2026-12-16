import XCTest
@testable import OpenspotCore

final class ForkShareTests: XCTestCase {
    private var places: AppPlaces!
    private let alice = DemoAccount.alice
    private let bob = DemoAccount.bob

    override func setUpWithError() throws {
        places = .test(in: try temporaryFolder())
    }

    private func package(_ word: String) throws -> SpotPackage {
        try SpotPackage(naming: [
            .init(path: "cups.spot/cups.sh", isExecutable: true, contents: Data(body(word).utf8)),
            .init(path: "cups.spot/spot.toml", isExecutable: false, contents: Data("id = \"cups\"\nmain = \"cups.sh\"\ntitle = 'Cups'\n".utf8))
        ])
    }

    private func body(_ word: String) -> String {
        "#!/bin/sh\necho \(word)\n"
    }

    private func folder(_ id: String) -> URL {
        places.spots.url.appendingPathComponent("\(id).spot", isDirectory: true)
    }

    private func edit(_ id: String, _ word: String) throws {
        try body(word).writeScript(to: folder(id).appendingPathComponent("cups.sh"))
    }

    private func share(_ id: String) async throws -> (package: SpotPackage, proof: SpotProof) {
        let spot = try XCTUnwrap(places.spots.scan().spots.first { $0.id == id })
        let record = AccountRecord(key: try alice.key(), handle: "alice")
        let signed = try await NextRelease(spot, in: places.spots, owner: record.account, places: places).signed { (record, record.key) }
        return try XCTUnwrap(signed)
    }

    private func makers(_ proof: SpotProof) throws -> [String] {
        let names = [try alice.key().account: "alice", try bob.key().account: "bob"]
        return proof.releases.map { names[$0.account] ?? "?" }
    }

    private func fork() throws -> (first: SpotProof, fork: SpotPackage) {
        let first = try XCTUnwrap(package("one").proven(spot: "cups").proof)
        try places.proofs.keep(first)
        return (first, try package("fork").proven(spot: "cups", words: bob.words, over: first))
    }

    private func keepBoth(_ fork: SpotPackage) throws {
        try fork.add(to: places.spots.url)
        try FileManager.default.moveItem(at: folder("cups"), to: folder("cups-2"))
        try Manifest.name(id: "cups-2", in: folder("cups-2"))
    }

    func testEachShareOfAnEditedForkKeepsItsMakerAndTheVersionBefore() async throws {
        let (first, fork) = try fork()
        try fork.add(to: places.spots.url)

        try edit("cups", "two")
        let one = try await share("cups").proof
        try edit("cups", "three")
        let two = try await share("cups").proof

        XCTAssertEqual(try makers(one), ["alice", "bob", "alice"])
        XCTAssertEqual(try makers(two), ["alice", "bob", "alice", "alice"])
        XCTAssertEqual(places.proofs.read(account: first.owner.id, spot: "cups"), first)
    }

    func testAShareOfAnEditedKeepBothCopyKeepsTheMakerAndItsSignedIDAndLeavesYoursApart() async throws {
        let (_, fork) = try fork()
        try keepBoth(fork)
        try package("one").add(to: places.spots.url)

        try edit("cups-2", "two")
        let copy = try await share("cups-2")
        try edit("cups", "mine")
        let yours = try await share("cups")

        XCTAssertEqual(try makers(copy.proof), ["alice", "bob", "alice"])
        XCTAssertNoThrow(try copy.package.checkedProof())
        XCTAssertEqual(Manifest(folder: folder("cups-2")).id, "cups-2")
        XCTAssertEqual(try makers(yours.proof), ["alice", "alice"])
    }

    func testAnUntouchedKeepBothCopyIsSharedAsItsMakerSignedIt() async throws {
        let (_, fork) = try fork()
        try keepBoth(fork)

        let shared = try await share("cups-2")

        XCTAssertEqual(shared.proof, fork.proof)
        XCTAssertNoThrow(try shared.package.checkedProof())
        let spot = try XCTUnwrap(places.spots.scan().spots.first)
        XCTAssertEqual(places.readProof(of: spot), fork.proof)
    }

    func testAShareOfYourSpotStillCountsOnFromYourLastVersion() async throws {
        let first = try package("one").proven(spot: "cups")
        try first.add(to: places.spots.url)

        try edit("cups", "two")
        _ = try await share("cups")
        try edit("cups", "three")
        let last = try await share("cups").proof

        XCTAssertEqual(last.version, 3)
        XCTAssertEqual(places.proofs.read(account: last.owner.id, spot: "cups"), last)
    }
}
