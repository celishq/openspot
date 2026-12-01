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
        let stamp = { (author: Author) in Dictionary(author.stamp, uniquingKeysWith: { _, last in last }) }

        XCTAssertEqual(stamp(Author(account: account, handle: "alice", chop: .plain))["title"], "@alice")
        XCTAssertEqual(stamp(Author(account: account, handle: "alice", chop: .plain))["detail"], AccountChain.suffix(of: account))
        XCTAssertEqual(stamp(Author(account: account, handle: "alice@openspot.sh", chop: .plain, isConfirmed: true))["title"], "@alice")
        XCTAssertEqual(stamp(Author(account: account, handle: "alice@openspot.sh", chop: .plain, isConfirmed: true))["detail"], "✓ openspot.sh")
        XCTAssertEqual(stamp(Author(account: account, handle: "alice", chop: .plain))["account"], account)
    }

    func testTheVersionsOfAnAuthorReadAsRuns() {
        let signed = { (versions: [Int]) in Author(account: self.account, handle: nil, chop: .plain, versions: versions).signed }

        XCTAssertEqual(signed([5]), "Version 5")
        XCTAssertEqual(signed([1, 2, 3, 4]), "Versions 1–4")
        XCTAssertEqual(signed([1, 2, 4]), "Versions 1–2, 4")
    }
}
