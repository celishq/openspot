import CryptoKit
import XCTest
@testable import OpenspotCore

final class SpotProofTests: XCTestCase {
    private let aliceWords = DemoAccount.alice.phrase
    private let bobWords = "legal winner thank year wave sausage worth useful legal winner thank yellow"

    private func key(_ words: String, _ index: Int = 0) throws -> AccountKey {
        try AccountKey(words: words.split(separator: " ").map(String.init), index: index)
    }

    private func files(_ text: String) -> [Release.File] {
        [Release.File(path: "cups.sh", contents: Data(text.utf8), isExecutable: true), Release.File(path: "spot.toml", contents: Data("title = \"Cups\"\n".utf8), isExecutable: false)]
    }

    private func release(_ proof: SpotProof?, _ account: AccountChain, _ key: AccountKey, _ text: String, handle: String, authors: [String] = []) throws -> SpotProof {
        let version = (proof?.releases.count ?? 0) + 1
        let release = try Release.sign(files(text), spot: "k3j9", version: version, account: account.id, handle: handle, parent: proof?.last.id, readme: "", authors: authors, by: key, at: Date(timeIntervalSince1970: 100))
        return try proof?.adding(release, by: account) ?? SpotProof(accounts: [account], releases: [release])
    }

    func testTheIDIsTheFirstAccountEventAndAKeyThatItNamedReplacesTheKey() throws {
        let alice = try AccountChain.begin(with: key(aliceWords))
        let rotated = try alice.rotated(to: key(aliceWords, 1))

        XCTAssertEqual(alice.id, alice.events[0].id)
        XCTAssertEqual(rotated.id, alice.id)
        XCTAssertEqual(rotated.current, try key(aliceWords, 1).publicKey)
        XCTAssertEqual(try AccountChain(events: rotated.events), rotated)
        XCTAssertEqual(alice.suffix.count, 6)
    }

    func testTheWordsGiveTheSameAccountEachTime() throws {
        let words = aliceWords.split(separator: " ").map(String.init)
        XCTAssertEqual(try AccountChain.derive(from: words, through: 2), try AccountChain.begin(with: key(aliceWords)).rotated(to: key(aliceWords, 1)).rotated(to: key(aliceWords, 2)))
    }

    func testEachKeyOfTheWordsNamesTheAccountAndAKeyWithoutWordsNamesNone() throws {
        let alice = try AccountChain.begin(with: key(aliceWords))

        XCTAssertEqual(try key(aliceWords).account, alice.id)
        XCTAssertEqual(try key(aliceWords, 2).account, alice.id)
        XCTAssertNil(try AccountKey(nsec: key(aliceWords).nsec).account)
    }

    func testAKeyThatTheAccountNeverNamedCannotReplaceTheKey() throws {
        let alice = try AccountChain.begin(with: key(aliceWords))
        XCTAssertThrowsError(try alice.rotated(to: key(aliceWords, 2)))
        XCTAssertThrowsError(try alice.rotated(to: key(bobWords, 1)))
    }

    func testAnAccountEventThatDoesNotFollowTheOneBeforeOrIsChangedIsRefused() throws {
        let alice = try AccountChain.begin(with: key(aliceWords)).rotated(to: key(aliceWords, 1))
        let twice = try alice.rotated(to: key(aliceWords, 2))
        let other = try AccountChain.begin(with: key(bobWords)).rotated(to: key(bobWords, 1))

        XCTAssertThrowsError(try AccountChain(events: [alice.events[0], other.events[1], twice.events[2]]))
        XCTAssertThrowsError(try AccountChain(events: [alice.events[0], alice.events[1], alice.events[1]]))
        XCTAssertThrowsError(try AccountChain(events: [alice.events[1]]))
        XCTAssertThrowsError(try AccountChain(events: [NostrEvent(line: alice.events[0].line.replacingOccurrences(of: "\"content\":\"\"", with: "\"content\":\"x\""))]))
    }

    func testAProofOfTwoReleasesNamesItsOwnerAndVersionAndReadsBackFromItsText() throws {
        let alice = try AccountChain.begin(with: key(aliceWords))
        let proof = try release(release(nil, alice, key(aliceWords), "1", handle: "alice"), alice, key(aliceWords), "2", handle: "alice")

        let read = try SpotProof(text: proof.text)

        XCTAssertNoThrow(try read.check(files("2")))
        XCTAssertEqual(read.owner.id, alice.id)
        XCTAssertEqual(read.version, 2)
        XCTAssertEqual(read.last.handle, "alice")
        XCTAssertNil(read.fork)
    }

    func testAChangedAMissingOrAnAddedFileIsRefused() throws {
        let alice = try AccountChain.begin(with: key(aliceWords))
        let proof = try release(nil, alice, key(aliceWords), "1", handle: "alice")

        XCTAssertThrowsError(try proof.check(files("one"))) { XCTAssertEqual(($0 as? SpotError)?.reason, "cups.sh changed after the spot was signed.") }
        XCTAssertThrowsError(try proof.check(Array(files("1").dropFirst()))) { XCTAssertEqual(($0 as? SpotError)?.reason, "cups.sh is missing, so this is not the spot that was signed.") }
        XCTAssertThrowsError(try proof.check(files("1") + [Release.File(path: "more.sh", contents: Data(), isExecutable: false)])) {
            XCTAssertEqual(($0 as? SpotError)?.reason, "more.sh was added after the spot was signed.")
        }
    }

    func testAReleaseWithAMissingParentAWrongVersionOrAStrangeKeyIsRefused() throws {
        let alice = try AccountChain.begin(with: key(aliceWords))
        let proof = try release(release(nil, alice, key(aliceWords), "1", handle: "alice"), alice, key(aliceWords), "2", handle: "alice")
        let skipped = try Release.sign(files("3"), spot: "k3j9", version: 2, account: alice.id, handle: nil, parent: proof.last.id, readme: "", by: key(aliceWords))
        let stranger = try Release.sign(files("3"), spot: "k3j9", version: 3, account: alice.id, handle: nil, parent: proof.last.id, readme: "", by: key(bobWords))

        XCTAssertThrowsError(try SpotProof(accounts: [alice], releases: [proof.releases[1]]))
        XCTAssertThrowsError(try proof.adding(skipped, by: alice))
        XCTAssertThrowsError(try proof.adding(stranger, by: alice))
    }

    func testAForkIsANewSpotOfItsSignerThatNamesTheReleaseItCameFrom() throws {
        let alice = try AccountChain.begin(with: key(aliceWords))
        let bob = try AccountChain.begin(with: key(bobWords))
        let alices = try release(release(nil, alice, key(aliceWords), "1", handle: "alice"), alice, key(aliceWords), "2", handle: "alice")

        let fork = try SpotProof(text: release(alices, bob, key(bobWords), "3", handle: "bob").text)

        XCTAssertEqual(fork.owner.id, bob.id)
        XCTAssertEqual(fork.version, 3)
        XCTAssertEqual(fork.fork?.account, alice.id)
        XCTAssertEqual(fork.fork?.version, 2)
    }

    func testAnOwnerReleaseOverAContributionKeepsTheSpotOfTheOwner() throws {
        let alice = try AccountChain.begin(with: key(aliceWords))
        let bob = try AccountChain.begin(with: key(bobWords))
        let bobs = try release(release(nil, alice, key(aliceWords), "1", handle: "alice"), bob, key(bobWords), "2", handle: "bob")

        let update = try release(bobs, alice, key(aliceWords), "3", handle: "alice")

        XCTAssertEqual(update.owner.id, alice.id)
        XCTAssertEqual(update.version, 3)
        XCTAssertNil(update.fork)
    }

    func testAnAuthorThatTheOwnerNamedSignsTheNextVersionOfTheOwnersSpot() throws {
        let alice = try AccountChain.begin(with: key(aliceWords))
        let bob = try AccountChain.begin(with: key(bobWords))
        let installed = try release(nil, alice, key(aliceWords), "1", handle: "alice", authors: [bob.id])

        let update = try SpotProof(text: release(installed, bob, key(bobWords), "2", handle: "bob").text)

        XCTAssertEqual(update.owner.id, alice.id)
        XCTAssertNil(update.fork)
        XCTAssertEqual(update.relation(to: installed.last.id, of: alice.id), .next)
        XCTAssertEqual(update.lines.first, "Signed by @bob·\(bob.suffix), account \(bob.id)")
        XCTAssertEqual(update.lines.last, "Owned by @alice·\(alice.suffix), account \(alice.id)")
        XCTAssertEqual(update.authors().map(\.account), [alice.id, bob.id])
        XCTAssertTrue(update.accepts(alice.id))
        XCTAssertTrue(update.accepts(bob.id))
        XCTAssertFalse(update.accepts(nil))
    }

    func testAnAuthorNamesNoOtherAuthorAndForksTheSpotOnceTheOwnerDropsIt() throws {
        let alice = try AccountChain.begin(with: key(aliceWords))
        let bob = try AccountChain.begin(with: key(bobWords))
        let carol = try AccountChain.begin(with: DemoAccount.carol.key())
        let second = try release(release(nil, alice, key(aliceWords), "1", handle: "alice", authors: [bob.id]), bob, key(bobWords), "2", handle: "bob", authors: [bob.id, carol.id])
        let third = try release(second, alice, key(aliceWords), "3", handle: "alice")

        XCTAssertEqual(second.named, [bob.id])
        XCTAssertEqual(try release(second, carol, DemoAccount.carol.key(), "3", handle: "carol").owner.id, carol.id)
        let fork = try release(third, bob, key(bobWords), "4", handle: "bob")
        XCTAssertEqual(fork.owner.id, bob.id)
        XCTAssertEqual(fork.fork?.version, 3)
        XCTAssertTrue(third.follows(second))
        XCTAssertFalse(fork.follows(third))
    }

    func testAReleaseThatNamesAnAuthorByAnythingButAnAccountIDIsRefused() throws {
        let alice = try AccountChain.begin(with: key(aliceWords))

        XCTAssertThrowsError(try release(nil, alice, key(aliceWords), "1", handle: "alice", authors: ["bob"])) {
            XCTAssertEqual(($0 as? SpotError)?.reason, "A release names an author that is not an account ID.")
        }
    }

    func testAReleaseOfAReplacedKeyCountsOnlyWhenALaterReleaseVouchesForIt() throws {
        let alice = try AccountChain.begin(with: key(aliceWords))
        let old = try release(nil, alice, key(aliceWords), "1", handle: "alice")
        let rotated = try alice.rotated(to: key(aliceWords, 1))

        XCTAssertThrowsError(try SpotProof(accounts: [rotated], releases: old.releases))
        XCTAssertNoThrow(try release(SpotProof(accounts: [alice], releases: old.releases), rotated, key(aliceWords, 1), "2", handle: "alice").check(files("2")))
    }

    func testANewProofIsTheNextReleaseAForkOrUnrelatedToTheInstalledRelease() throws {
        let alice = try AccountChain.begin(with: key(aliceWords))
        let bob = try AccountChain.begin(with: key(bobWords))
        let installed = try release(nil, alice, key(aliceWords), "1", handle: "alice")
        let contribution = try release(installed, bob, key(bobWords), "2", handle: "bob")

        XCTAssertEqual(try release(installed, alice, key(aliceWords), "2", handle: "alice").relation(to: installed.last.id, of: alice.id), .next)
        XCTAssertEqual(contribution.relation(to: installed.last.id, of: alice.id), .fork)
        XCTAssertEqual(try release(contribution, alice, key(aliceWords), "3", handle: "alice").relation(to: installed.last.id, of: alice.id), .next)
        XCTAssertEqual(try release(nil, alice, key(aliceWords), "2", handle: "alice").relation(to: installed.last.id, of: alice.id), .unrelated)
        XCTAssertEqual(try release(nil, bob, key(bobWords), "2", handle: "bob").relation(to: installed.last.id, of: alice.id), .unrelated)
    }

    func testTheAuthorsAreTheOwnerFirstThenEachOtherSignerWithTheVersionsTheySignedAndTheForkMarked() throws {
        let alice = try AccountChain.begin(with: key(aliceWords))
        let bob = try AccountChain.begin(with: key(bobWords))
        let alices = try release(release(nil, alice, key(aliceWords), "1", handle: "alice"), alice, key(aliceWords), "2", handle: "alice")
        let fork = try release(release(alices, bob, key(bobWords), "3", handle: "bob"), bob, key(bobWords), "4", handle: "bob")

        let authors = fork.authors()

        XCTAssertEqual(authors.map(\.account), [bob.id, alice.id])
        XCTAssertEqual(authors.map(\.signed), ["Versions 3–4", "Versions 1–2"])
        XCTAssertEqual(authors.map(\.isForkSource), [false, true])
        XCTAssertEqual(authors.map(\.handle), ["bob", "alice"])
        XCTAssertEqual(try release(alices, alice, key(aliceWords), "3", handle: "alice").authors().map(\.signed), ["Versions 1–3"])
    }

    func testAnAuthorCarriesTheShortFormOfTheKeyThatItsAccountHoldsNow() throws {
        let next = try key(aliceWords, 1)
        let account = try AccountChain.begin(with: key(aliceWords)).rotated(to: next)
        let author = try XCTUnwrap(release(nil, account, next, "1", handle: "alice").authors().first)

        XCTAssertEqual(author.shortKey, AccountKey.short(next.npub))
        XCTAssertEqual(author.with(.plain, isConfirmed: true).shortKey, author.shortKey)
        XCTAssertNil(Author(account: author.account, handle: "alice", chop: .plain).shortKey)
    }

    func testAReleaseNamesTheChopOfItsSignerAndTheProofKeepsItsHash() throws {
        let alice = try AccountChain.begin(with: key(aliceWords))
        let chop = FileHash.name(of: Data("{}".utf8))
        let signed = try Release.sign(files("1"), spot: "k3j9", version: 1, account: alice.id, handle: "alice", parent: nil, readme: "", chop: chop, by: key(aliceWords))
        let proof = try SpotProof(text: SpotProof(accounts: [alice], releases: [signed]).text)

        XCTAssertEqual(proof.last.chop, chop)
        XCTAssertEqual(proof.chop(of: alice.id), chop)
        XCTAssertTrue(proof.hashes.contains(chop))
        XCTAssertEqual(signed.event.tags.first { $0.first == "chop" }, ["chop", chop])
    }

    func testAReleaseNamesEachFileBySHA256() throws {
        let alice = try AccountChain.begin(with: key(aliceWords))
        let proof = try SpotProof(text: release(nil, alice, key(aliceWords), "one", handle: "alice").text)

        XCTAssertEqual(proof.last.files.first { $0.path == "cups.sh" }?.hash, "sha256:" + SHA256.hash(data: Data("one".utf8)).map { String(format: "%02x", $0) }.joined())
    }

    func testAReleaseThatNamesABLAKE3HashIsRefused() throws {
        let alice = try AccountChain.begin(with: key(aliceWords))
        let signed = try Release.sign(files("one"), spot: "k3j9", version: 1, account: alice.id, handle: "alice", parent: nil, readme: "", by: key(aliceWords))
        let tags = signed.event.tags.map { $0.first == "file" ? [$0[0], $0[1], "b3:" + $0[2].dropFirst("sha256:".count), $0[3], $0[4]] : $0 }
        let b3 = try NostrEvent.sign(kind: Release.kind, tags: tags, content: "", by: key(aliceWords))

        XCTAssertThrowsError(try Release(event: b3))
        XCTAssertThrowsError(try SpotProof(text: alice.events.map { $0.line + "\n" }.joined() + b3.line + "\n"))
    }
}
