import XCTest
@testable import OpenspotCore

final class AuthorTests: XCTestCase {
    private let account = "5e297f06b331235ea62f9854d099835e0725e09a0e12fae0c9135b7ea62ccd51"

    func testAConfirmedHandleIsTheNameAndAnotherCarriesTheSixSignsOfTheID() {
        let suffix = AccountChain.suffix(of: account)

        XCTAssertEqual(Author(account: account, handle: "alice", chop: .plain, isConfirmed: true).name, "@alice")
        XCTAssertEqual(Author(account: account, handle: "alice", chop: .plain).name, "@alice·\(suffix)")
        XCTAssertEqual(Author(account: account, handle: nil, chop: .plain).name, suffix)
    }

    func testTheStampShowsTheHandleOverTheSixSignsOrTheMarkOfItsRegistry() {
        let stamp = { (author: Author) in Dictionary(author.stamp(of: nil), uniquingKeysWith: { _, last in last }) }

        XCTAssertEqual(stamp(Author(account: account, handle: "alice", chop: .plain))["title"], "@alice")
        XCTAssertEqual(stamp(Author(account: account, handle: "alice", chop: .plain))["detail"], AccountChain.suffix(of: account))
        XCTAssertEqual(stamp(Author(account: account, handle: "alice@openspot.sh", chop: .plain, isConfirmed: true))["title"], "@alice")
        XCTAssertEqual(stamp(Author(account: account, handle: "alice@openspot.sh", chop: .plain, isConfirmed: true))["detail"], "✓ openspot.sh")
        XCTAssertEqual(stamp(Author(account: account, handle: "alice", chop: .plain))["account"], account)
    }

    func testTheStampOfYourOwnAccountShowsItsKeyAndItsStartAndAnotherDoesNot() {
        let npub = "npub1xk85abcdefghijklmnopqrstuvlqwscnwr"
        let owner = { (id: String) in AccountStatus(id: id, npub: npub, handle: "alice", since: "2026-12-04") }
        let author = Author(account: account, handle: "alice@openspot.sh", chop: .plain, isConfirmed: true)
        let stamp = { (owner: AccountStatus) in Dictionary(author.stamp(of: owner), uniquingKeysWith: { _, last in last }) }

        XCTAssertEqual(stamp(owner(account))["title"], "@alice")
        XCTAssertEqual(stamp(owner(account))["mark"], "✓ openspot.sh")
        XCTAssertEqual(stamp(owner(account))["detail"], "npub1xk85a…scnwr")
        XCTAssertEqual(stamp(owner(account))["since"], "Since December 2026")
        XCTAssertEqual(stamp(owner("another"))["detail"], "✓ openspot.sh")
        XCTAssertNil(stamp(owner("another"))["mark"])
        XCTAssertNil(stamp(owner("another"))["since"])
    }

    func testTheVersionsOfAnAuthorReadAsRuns() {
        let signed = { (versions: [Int]) in Author(account: self.account, handle: nil, chop: .plain, versions: versions).signed }

        XCTAssertEqual(signed([5]), "Version 5")
        XCTAssertEqual(signed([1, 2, 3, 4]), "Versions 1–4")
        XCTAssertEqual(signed([1, 2, 4]), "Versions 1–2, 4")
    }
}
