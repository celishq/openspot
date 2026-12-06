import XCTest
@testable import OpenspotCore

final class SpotFileProofTests: XCTestCase {
    func testAZippedSpotHoldsItsFilesAtTheTopAndItsProofAndPassesVerify() throws {
        let key = try AccountKey(words: "abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon about".split(separator: " ").map(String.init))
        let account = try AccountChain.begin(with: key)
        let package = try SpotPackage(naming: [
            .init(path: "cups.spot/spot.toml", isExecutable: false, contents: Data("title = \"Cups\"\n".utf8)),
            .init(path: "cups.spot/cups.sh", isExecutable: true, contents: Data("echo 1\n".utf8))
        ])
        let release = try Release.sign(package.releaseFiles(in: "cups.spot"), spot: "k3j9", version: 1, account: account.id, handle: "alice", parent: nil, readme: "", by: key)
        let file = try temporaryFolder().appendingPathComponent("Cups.spot")

        try package.proving(SpotProof(accounts: [account], releases: [release])).zip(to: file)
        let opened = try SpotPackage(contentsOf: file)

        XCTAssertEqual(opened.roots, ["cups.spot"])
        XCTAssertEqual(try opened.checkedProof().lines.first, "Signed by @alice·\(account.suffix), account \(account.id)")
    }

    func testAFolderWhoseFileChangedAfterItsReleaseFailsVerify() throws {
        let key = try AccountKey(words: "abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon about".split(separator: " ").map(String.init))
        let account = try AccountChain.begin(with: key)
        let folder = try temporaryFolder().appendingPathComponent("cups.spot", isDirectory: true)
        try FileManager.default.createDirectory(at: folder.appendingPathComponent(SpotProof.folder), withIntermediateDirectories: true)
        try Data("title = \"Cups\"\n".utf8).write(to: folder.appendingPathComponent("spot.toml"))
        let release = try Release.sign(SpotPackage(contentsOf: folder).releaseFiles(in: "cups.spot"), spot: "k3j9", version: 1, account: account.id, handle: "alice", parent: nil, readme: "", by: key)
        try Data(SpotProof(accounts: [account], releases: [release]).text.utf8).write(to: folder.appendingPathComponent(SpotProof.folder).appendingPathComponent(SpotProof.fileName))
        XCTAssertNoThrow(try SpotPackage(contentsOf: folder).checkedProof())

        try Data("title = \"Mugs\"\n".utf8).write(to: folder.appendingPathComponent("spot.toml"))

        XCTAssertThrowsError(try SpotPackage(contentsOf: folder).checkedProof()) { XCTAssertEqual(($0 as? SpotError)?.reason, "spot.toml changed after the spot was signed.") }
    }

    func testAFolderReadsItsProofOnceAndAProofThatIsNotEventsStopsTheRead() throws {
        let folder = try temporaryFolder().appendingPathComponent("cups.spot", isDirectory: true)
        try FileManager.default.createDirectory(at: folder.appendingPathComponent(SpotProof.folder), withIntermediateDirectories: true)
        try Data("title = \"Cups\"\n".utf8).write(to: folder.appendingPathComponent("spot.toml"))
        let proven = try SpotPackage(contentsOf: folder).proven()
        try Data(try XCTUnwrap(proven.proof).text.utf8).write(to: folder.appendingPathComponent(SpotProof.folder).appendingPathComponent(SpotProof.fileName))

        XCTAssertEqual(try SpotPackage(contentsOf: folder).proof, proven.proof)

        try Data("not an event\n".utf8).write(to: folder.appendingPathComponent(SpotProof.folder).appendingPathComponent(SpotProof.fileName))
        XCTAssertThrowsError(try SpotPackage(contentsOf: folder)) { XCTAssertEqual(($0 as? SpotError)?.reason, "A line of the proof is not a Nostr event.") }
    }
}
