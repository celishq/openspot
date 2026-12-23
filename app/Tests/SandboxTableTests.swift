import XCTest
@testable import OpenspotCore

final class SandboxTableTests: XCTestCase {
    private func words(_ uses: Set<SpotUse>, in folder: URL) -> [String] {
        Sandbox(uses: uses).words(data: folder.path + "/data", temp: folder.path + "/temp", home: folder.path + "/home")
    }

    func testTheTableNamesEachUseThatOpensTheSandbox() throws {
        let folder = try temporaryFolder()
        let listed = try RepoDoc("docs/reference/sandbox.md").table("A spot reaches", under: "What a spot can reach").codes(of: "Opened by").compactMap(SpotUse.init(rawValue:))
        let opening = SpotUse.allCases.filter { use in
            SpotUse.runsOutsideTheSandbox([use]) || words([use], in: folder) != words([], in: folder)
        }

        XCTAssertEqual(Set(listed), Set(opening))
    }
}
