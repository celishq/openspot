import XCTest
@testable import OpenspotCore

@MainActor
final class AppCallTests: XCTestCase {
    private final class Acts: @unchecked Sendable {
        private let lock = NSLock()
        private var kept: [String] = []

        var all: [String] { lock.withLock { kept } }

        func keep(_ act: String) {
            lock.withLock { kept.append(act) }
        }
    }

    private var folder: URL!
    private var runs: SpotRuns!
    private let acts = Acts()

    override func setUp() async throws {
        folder = try temporaryFolder()
        runs = SpotRuns()
    }

    private func api(refusal: String? = nil) -> CommandAPI {
        let mac = Mac(
            quitApp: { [acts] app in
                if let refusal { throw SpotError.failed(1, refusal) }
                acts.keep("quit " + app.path)
            },
            trashFiles: { [acts] files in
                if let refusal { throw SpotError.failed(1, refusal) }
                acts.keep("trash " + files.map(\.lastPathComponent).joined(separator: " "))
            }
        )
        return CommandAPI(mac: mac, places: .test(["OPENSPOT_CONFIG": folder.path]), app: FakeRunningApp(), runs: runs)
    }

    private func spot(isBuiltIn: Bool) -> Spot {
        let spot = Spot(id: "apps", name: "Apps", url: folder.appendingPathComponent("apps.sh"), dataName: "apps", uses: [.app])
        return isBuiltIn ? spot.builtIn() : spot
    }

    private func call(_ arguments: [String], from spot: Spot?, api: CommandAPI) async throws -> CommandAnswer {
        let request = CommandRequest(arguments: arguments, folder: folder.path, caller: spot.map { runs.callers.issue(for: $0) })
        let parsed = api.admit(try XCTUnwrap(api.call(of: request)), request: request)
        let work = try XCTUnwrap(api.work(for: parsed, request: request, input: { "" }))
        return await work()
    }

    private func file(_ name: String) throws -> URL {
        let url = folder.appendingPathComponent(name)
        try Data().write(to: url)
        return url
    }

    func testAnOwnSpotQuitsAnotherAppAndMovesEachPathToTheTrash() async throws {
        let api = api()
        let a = try file("a.txt")
        let b = try file("b.app")

        let quit = try await call(["app", "quit", "/Applications/Zed.app"], from: spot(isBuiltIn: true), api: api)
        let trash = try await call(["app", "trash", a.path, b.path], from: spot(isBuiltIn: true), api: api)

        XCTAssertEqual([quit.code, trash.code], [0, 0], quit.errors + trash.errors)
        XCTAssertEqual(acts.all, ["quit /Applications/Zed.app", "trash a.txt b.app"])
    }

    func testATrashOfAMissingPathMovesNothing() async throws {
        let a = try file("a.txt")
        let gone = folder.appendingPathComponent("gone.txt").path

        let trash = try await call(["app", "trash", a.path, gone], from: spot(isBuiltIn: true), api: api())

        XCTAssertNotEqual(trash.code, 0)
        XCTAssertEqual(trash.errors, "Openspot cannot find \(gone), so it moved nothing to the Trash.\n")
        XCTAssertEqual(acts.all, [])
    }

    func testAFailedQuitOrMoveSaysWhyTheMacRefused() async throws {
        let api = api(refusal: "You don’t have permission to move Zed to the Trash.")
        let a = try file("a.txt")

        let trash = try await call(["app", "trash", a.path], from: spot(isBuiltIn: true), api: api)
        let quit = try await call(["app", "quit", "/Applications/Zed.app"], from: spot(isBuiltIn: true), api: api)

        XCTAssertEqual(trash.errors, "You don’t have permission to move Zed to the Trash.\n")
        XCTAssertNotEqual(quit.code, 0)
    }

    func testOnlyOpenspotsOwnSpotsQuitAnotherAppOrMoveFilesToTheTrash() async throws {
        let api = api()
        let a = try file("a.txt")

        let quit = try await call(["app", "quit", "/Applications/Zed.app"], from: spot(isBuiltIn: false), api: api)
        let trash = try await call(["app", "trash", a.path], from: spot(isBuiltIn: false), api: api)

        XCTAssertEqual(quit.errors, "Apps cannot quit another app. Only Openspot's own spots and you can.\n")
        XCTAssertEqual(trash.errors, "Apps cannot move files to the Trash. Only Openspot's own spots and you can.\n")
        XCTAssertEqual(acts.all, [])
    }
}
