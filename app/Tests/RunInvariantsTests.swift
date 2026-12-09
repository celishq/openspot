import XCTest
@testable import OpenspotCore

@MainActor
final class RunInvariantsTests: SpotRunsCase {
    func testARunThatStillWorksAtTheQuitIsSeenOpenAndKeepsEachInvariantOnceItsRunsQuit() async throws {
        try script(toml: TestSpot.sheet, "sleep 300 >/dev/null 2>&1 &\necho $! > '\(path("child"))'\nprintf 'item=a\\ntitle=A\\n---\\n'\nwait")
        let sheet = try sheet()
        runs.panelOpened()
        sheet.open {}
        let child = try await pid("child")
        let invariants = RunInvariants(runs: runs, folder: folder)
        let group = try XCTUnwrap(invariants.links().first?.group)
        try await wait("the child among the processes of the run") { invariants.processes().contains(child) }

        XCTAssertEqual(invariants.processes(), [group, child].sorted())
        XCTAssertEqual(invariants.ownerFaults(), [])
        XCTAssertEqual(invariants.openCalls, ["script show"])
        XCTAssertEqual(invariants.groupsLeft(), ["process group \(group)"])
        XCTAssertEqual(invariants.tokenFaults(), ["the token of process group \(group) is still taken"])

        try await checkRunInvariants(of: runs, in: folder)

        XCTAssertEqual(invariants.processes(), [])
        XCTAssertNotEqual(kill(child, 0), 0)
    }
}
