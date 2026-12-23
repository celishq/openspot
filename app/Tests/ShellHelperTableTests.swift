import XCTest
@testable import OpenspotCore

final class ShellHelperTableTests: XCTestCase {
    func testTheTableHoldsEachFunctionOfTheHelperOnce() throws {
        let script = try RepoDoc("app/Shell/openspot.sh").text
        let functions = RepoDoc.matches(#"(?m)^([a-z][a-z_]*)\(\)"#, in: script).map { $0[1] }
        let listed = try RepoDoc("docs/reference/protocol.md").table("Function", under: "The shell helper").keys(of: "Function").map { $0.components(separatedBy: " ")[0] }

        XCTAssertEqual(listed.sorted(), functions.sorted())
    }
}
