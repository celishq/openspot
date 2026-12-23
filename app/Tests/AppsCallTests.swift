import XCTest
@testable import OpenspotCore

final class AppsCallTests: XCTestCase {
    private struct Apps: MacApps {
        var asks: @Sendable (String) async throws -> Void = { _ in }

        func list() async throws -> [MacApp] {
            [MacApp(id: "a.one", name: "One", pid: 7, path: "/Applications/One.app"), MacApp(id: "a.two", name: "Two", pid: 8, isHidden: true)]
        }

        func front() async -> MacApp? { nil }
        func name(of id: String) -> String? { nil }
        func place(of id: String) -> String? { nil }
        func quit(_ id: String) async throws { try await asks(id) }
    }

    private func answer(_ arguments: [String], quit: @escaping @Sendable (String) async throws -> Void = { _ in }) async throws -> CommandAnswer {
        try await XCTUnwrap(CommandAPI(mac: Mac(apps: Apps(asks: quit)), places: .test([:])).work(for: .test(arguments)))()
    }

    func testTheListPrintsABlockForEachOpenAppOrForTheOneAskedFor() async throws {
        let each = try await answer(["apps", "list"])
        let one = try await answer(["apps", "list", "a.two"])
        let closed = try await answer(["apps", "list", "a.closed"])
        let json = try await answer(["apps", "list", "--json", "a.one"])

        XCTAssertEqual(each.output, "item=a.one\ntitle=One\npid=7\npath=/Applications/One.app\n\nitem=a.two\ntitle=Two\npid=8\n\n")
        XCTAssertEqual(one.output, "item=a.two\ntitle=Two\npid=8\n\n")
        XCTAssertEqual(closed, CommandAnswer())
        XCTAssertEqual(json.output, #"[{"id":"a.one","name":"One","path":"/Applications/One.app","pid":7}]"# + "\n")
    }

    func testAShowMayReadTheOpenApps() {
        XCTAssertEqual(CommandLineCall(arguments: ["apps", "list"], reason: "panel")?.isFault, false)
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

    func testAppsQuitAsksTheAppAndNeedsAnApp() async throws {
        let asked = LockedList()

        let answer = try await answer(["apps", "quit", "com.apple.Safari"]) { asked.add($0) }

        XCTAssertEqual(answer, CommandAnswer())
        XCTAssertEqual(asked.all, ["com.apple.Safari"])
        XCTAssertEqual(CommandLineCall(arguments: ["apps", "quit"])?.isFault, true)
        XCTAssertEqual(CommandLineCall(arguments: ["apps", "quit", "a"])?.use?.use, .apps)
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

        XCTAssertTrue(UseCommand.all(for: [.apps]).contains { $0.words == ["apps", "quit"] })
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
