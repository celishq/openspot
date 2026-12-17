import XCTest
@testable import OpenspotCore

final class QuitAppCallTests: XCTestCase {
    private func answer(_ arguments: [String], quit: @escaping @Sendable (String) async throws -> Void) async throws -> CommandAnswer {
        try await XCTUnwrap(CommandAPI(mac: Mac(quitApp: quit), places: .test([:])).work(for: .test(arguments)))()
    }

    func testABundleIDAsksThatAppToQuitAndLeavesOpenspotOpen() async throws {
        let asked = LockedList()

        let answer = try await answer(["app", "quit", "com.apple.Safari"]) { asked.add($0) }

        XCTAssertEqual(answer, CommandAnswer())
        XCTAssertEqual(asked.all, ["com.apple.Safari"])
    }

    func testAnAppThatCannotBeAskedFailsTheCall() async throws {
        let answer = try await answer(["app", "quit", "a.stuck"]) { _ in throw SpotError.fault("Openspot cannot ask Stuck to quit.") }

        XCTAssertEqual(answer.code, 1)
        XCTAssertEqual(answer.errors, "Openspot cannot ask Stuck to quit.\n")
    }

    func testAnEmptyBundleIDQuitsNothing() {
        XCTAssertEqual(CommandLineCall(arguments: ["app", "quit", ""])?.isFault, true)
    }

    func testAReadCannotAskAnAppToQuit() {
        XCTAssertEqual(
            CommandLineCall(arguments: ["app", "quit", "a"], reason: "panel")?.value as? CallFault,
            .refused("`openspot app quit` asks an app to quit, so it cannot run in a show. Run it from a pick or an action.")
        )
    }

    func testTheCheckTakesACallWhoseBundleIDIsAVariableWithAppsAndRefusesItWithNeitherUse() throws {
        let file = try temporaryFolder().appendingPathComponent("a.sh")
        try "#!/bin/sh\nopenspot app quit \"$1\"\n".write(to: file, atomically: true, encoding: .utf8)
        func faults(_ uses: Set<SpotUse>) -> Int {
            SpotCheck.useFaults(of: Spot(id: "a", name: "A", url: file, uses: uses), files: [file]).count
        }

        XCTAssertEqual(faults([.apps]), 0)
        XCTAssertEqual(faults([.windows]), 1)
    }

    func testASpotWithAppsHasTheCommandInItsListAndOneWithNeitherUseHasNot() {
        func names(_ uses: Set<SpotUse>) -> Bool {
            UseCommand.all(for: uses).contains { $0.words == ["app", "quit"] }
        }

        XCTAssertTrue(names([.apps]))
        XCTAssertTrue(names([.app]))
        XCTAssertFalse(names([.windows]))
    }
}

private final class LockedList: @unchecked Sendable {
    private let lock = NSLock()
    private var kept: [String] = []

    var all: [String] { lock.withLock { kept } }

    func add(_ word: String) {
        lock.withLock { kept.append(word) }
    }
}
