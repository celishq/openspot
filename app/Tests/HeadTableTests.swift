import XCTest
@testable import OpenspotCore

final class HeadTableTests: XCTestCase {
    func testTheTableOfTheHeadHoldsEachKeyOfTheHeadOnce() throws {
        let keys = try RepoDoc("docs/reference/blocks.md").table("Key", under: "The head").keys(of: "Key")

        XCTAssertEqual(keys.sorted(), Set(RootKey.allCases.map(\.rawValue)).subtracting(RootKey.marks).subtracting(RootKey.appKeys).subtracting(RootKey.answers).sorted())
    }

    func testTheTableOfTheAnswerHoldsEachKindOfAnswerOnce() throws {
        let keys = try RepoDoc("docs/reference/protocol.md").table("Key", under: "The answer").keys(of: "Key")

        XCTAssertEqual(keys.sorted(), RootKey.answers.map { "\($0)=" }.sorted())
    }
}
