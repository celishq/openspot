import XCTest
@testable import OpenspotCore

final class SignedHistoryTests: XCTestCase {
    private let aliceWords = DemoAccount.alice.phrase
    private let bobWords = "legal winner thank year wave sausage worth useful legal winner thank yellow"
    private let carolWords = "letter advice cage absurd amount doctor acoustic avoid letter advice cage above"
    private let start = Date(timeIntervalSince1970: 1_793_000_000)

    private func key(_ words: String) throws -> AccountKey {
        try AccountKey(words: words.split(separator: " ").map(String.init), index: 0)
    }

    private func release(_ proof: SpotProof?, _ words: String, _ handle: String, day: Double, readme: String = "") throws -> SpotProof {
        let key = try key(words)
        let account = try AccountChain.begin(with: key)
        let version = (proof?.releases.count ?? 0) + 1
        let files = [Release.File(path: "cups.sh", contents: Data("\(handle) \(version)".utf8), isExecutable: true)]
        let release = try Release.sign(files, spot: "k3j9", version: version, account: account.id, handle: handle, parent: proof?.last.id, readme: readme, by: key, at: start + day * 86_400)
        return try proof?.adding(release, by: account) ?? SpotProof(accounts: [account], releases: [release])
    }

    private func day(_ offset: Double) -> String {
        Date.FormatStyle(locale: Locale(identifier: "en_GB"), calendar: .current, timeZone: Calendar.current.timeZone).day().month(.abbreviated).format(start + offset * 86_400)
    }

    func testEachRunOfOneAccountIsOneRunWithItsVersionsAndItsDay() throws {
        var proof = try release(nil, aliceWords, "alice", day: 0)
        proof = try release(proof, aliceWords, "alice", day: 1)
        proof = try release(proof, bobWords, "bob", day: 2)
        proof = try release(proof, aliceWords, "alice", day: 3)
        proof = try release(proof, carolWords, "carol", day: 4)

        let runs = proof.history(of: proof.authors(), now: start).runs

        XCTAssertEqual(runs.map(\.author.handle), ["alice", "bob", "alice", "carol"])
        XCTAssertEqual(runs.map(\.isOwner), [false, false, false, true])
        XCTAssertEqual(runs.map(\.line), ["Versions 1–2 · \(day(1))", "Version 3 · \(day(2))", "Version 4 · \(day(3))", "Version 5 · \(day(4))"])
    }

    func testOneAuthorGivesOneRunThatOwnsTheSpot() throws {
        var proof = try release(nil, aliceWords, "alice", day: 0)
        proof = try release(proof, aliceWords, "alice", day: 1)

        let runs = proof.history(of: proof.authors(), now: start).runs

        XCTAssertEqual(runs.count, 1)
        XCTAssertTrue(runs[0].isOwner)
        XCTAssertEqual(runs[0].line, "Versions 1–2 · \(day(1))")
    }

    func testTheReleasesListEachVersionNewestFirstWithWhatItIsAndMarkTheFork() throws {
        var proof = try release(nil, aliceWords, "alice", day: 0, readme: "Counts cups.\nMore.\n")
        proof = try release(proof, aliceWords, "alice", day: 1, readme: "Counts cups.\nMore.\n")
        proof = try release(proof, aliceWords, "alice", day: 2, readme: "Counts cups and mugs.\n")
        proof = try release(proof, bobWords, "bob", day: 3, readme: "Counts cups and mugs.\n")
        proof = try release(proof, aliceWords, "alice", day: 4, readme: "Counts cups and mugs.\n")
        proof = try release(proof, carolWords, "carol", day: 5, readme: "Counts cups and mugs.\n")

        let history = proof.history(of: proof.authors(), now: start)
        let releases = history.releases
        let alice = releases.first { $0.author.handle == "alice" }?.author.name ?? ""
        let bob = releases.first { $0.author.handle == "bob" }?.author.name ?? ""

        XCTAssertEqual(history.version, 6)
        XCTAssertEqual(StoreFacts(history: history, date: nil, files: [], trust: []).date, day(5))
        XCTAssertEqual(StoreFacts(history: history, date: "8 Dec", files: [], trust: []).date, "8 Dec")
        XCTAssertEqual(releases.map(\.version), [6, 5, 4, 3, 2, 1])
        XCTAssertEqual(releases.map(\.line), (0..<6).reversed().map { "Version \($0 + 1) · \(day(Double($0)))" })
        XCTAssertEqual(releases.map(\.note), [
            "Forked from \(alice) Version 5",
            "A change on \(bob) Version 4",
            "A change on \(alice) Version 3",
            "Counts cups and mugs.",
            nil,
            "Counts cups."
        ])
        XCTAssertEqual(releases.map(\.isFork), [true, false, false, false, false, false])
        XCTAssertEqual(releases.map(\.isOwner), [true, false, false, false, false, false])
    }

    func testAHistoryNamesItsOwnerAndAnEmptyOneSaysUnsigned() throws {
        let proof = try release(nil, aliceWords, "alice", day: 0)
        let history = proof.history(of: proof.authors(), now: start)

        XCTAssertTrue(history.isSigned)
        XCTAssertEqual(history.author, history.authors[0].name)
        XCTAssertFalse(SignedHistory.unsigned.isSigned)
        XCTAssertEqual(SignedHistory.unsigned.author, "Unsigned")
        XCTAssertNil(SignedHistory.unsigned.version)
    }
}
