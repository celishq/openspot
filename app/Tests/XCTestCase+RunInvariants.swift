import XCTest
@testable import OpenspotCore

extension XCTestCase {
    @MainActor
    func checkRunInvariants(of runs: SpotRuns, in folder: URL, file: StaticString = #filePath, line: UInt = #line) async throws {
        let invariants = RunInvariants(runs: runs, folder: folder)
        XCTAssertEqual(invariants.ownerFaults(), [], file: file, line: line)
        runs.quit()
        try await wait("the end of each call", until: { invariants.openCalls.isEmpty }, file: file, line: line)
        try await wait("the end of each process group", until: { invariants.groupsLeft().isEmpty }, file: file, line: line)
        XCTAssertEqual(invariants.tokenFaults(), [], file: file, line: line)
        try await wait("the end of each token", until: { runs.callers.tokenCount == 0 }, file: file, line: line)
    }
}
