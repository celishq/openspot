import XCTest
@testable import OpenspotCore

final class SignedRunTests: XCTestCase {
    private let aliceWords = "abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon abandon about"
    private let bobWords = "legal winner thank year wave sausage worth useful legal winner thank yellow"
    private let carolWords = "letter advice cage absurd amount doctor acoustic avoid letter advice cage above"
    private let start = Date(timeIntervalSince1970: 1_793_000_000)

    private func key(_ words: String) throws -> AccountKey {
        try AccountKey(words: words.split(separator: " ").map(String.init), index: 0)
    }

    private func release(_ proof: SpotProof?, _ words: String, _ handle: String, day: Double) throws -> SpotProof {
        let key = try key(words)
        let account = try AccountChain.begin(with: key)
        let version = (proof?.releases.count ?? 0) + 1
        let files = [Release.File(path: "cups.sh", contents: Data("\(handle) \(version)".utf8), isExecutable: true)]
        let release = try Release.sign(files, spot: "k3j9", version: version, account: account.id, handle: handle, parent: proof?.last.id, readme: "", by: key, at: start + day * 86_400)
        return try proof?.adding(release, by: account) ?? SpotProof(accounts: [account], releases: [release])
    }

    private func day(_ offset: Double) -> String {
        Date.FormatStyle(locale: Locale(identifier: "en_GB"), calendar: .current, timeZone: Calendar.current.timeZone).day().month(.abbreviated).format(start + offset * 86_400)
    }

    func testEachRunOfOneAccountIsOneRunWithItsVersionsItsSourceAndItsDay() throws {
        var proof = try release(nil, aliceWords, "alice", day: 0)
        proof = try release(proof, aliceWords, "alice", day: 1)
        proof = try release(proof, bobWords, "bob", day: 2)
        proof = try release(proof, aliceWords, "alice", day: 3)
        proof = try release(proof, carolWords, "carol", day: 4)

        let runs = proof.runs(of: proof.authors(), now: start)

        XCTAssertEqual(runs.map(\.author.handle), ["alice", "bob", "alice", "carol"])
        XCTAssertEqual(runs.map(\.isOwner), [false, false, false, true])
        let alice = runs[0].author.name
        XCTAssertEqual(runs.map(\.line), ["Versions 1–2 · \(day(1))", "Version 3 · \(day(2))", "Version 4 · \(day(3))", "Version 5 · \(day(4))"])
        XCTAssertEqual(runs.map(\.origin), [
            nil,
            "A change on \(alice) Version 2",
            "A change on \(runs[1].author.name) Version 3",
            "Forked from \(alice) Version 4"
        ])
    }

    func testOneAuthorGivesOneRunThatOwnsTheSpot() throws {
        var proof = try release(nil, aliceWords, "alice", day: 0)
        proof = try release(proof, aliceWords, "alice", day: 1)

        let runs = proof.runs(of: proof.authors(), now: start)

        XCTAssertEqual(runs.count, 1)
        XCTAssertTrue(runs[0].isOwner)
        XCTAssertEqual(runs[0].line, "Versions 1–2 · \(day(1))")
        XCTAssertNil(runs[0].origin)
    }
}
