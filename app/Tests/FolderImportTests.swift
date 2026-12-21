import XCTest
@testable import OpenspotCore

@MainActor
final class FolderImportTests: XCTestCase {
    private var root: URL!
    private var places: AppPlaces!
    private var toasts: [String] = []

    override func setUp() async throws {
        root = try temporaryFolder()
        let trash = root.appendingPathComponent("trash", isDirectory: true)
        try FileManager.default.createDirectory(at: trash, withIntermediateDirectories: true)
        places = AppPlaces(
            environment: ["OPENSPOT_CONFIG": root.appendingPathComponent("config").path, "OPENSPOT_SPOTS": spots.path, "OPENSPOT_CORE": core.path],
            home: root,
            defaults: UserDefaults(suiteName: "openspot-folder-import-\(UUID().uuidString)") ?? .standard,
            trash: { url in try FileManager.default.moveItem(at: url, to: trash.appendingPathComponent(UUID().uuidString + "-" + url.lastPathComponent)) },
            defaultConfig: nil,
            servers: .test
        )
        try "#!/bin/sh\n".writeScript(to: core.appendingPathComponent("timer.spot/timer.sh"), toml: "title = 'Timer'")
        try "#!/bin/sh\necho clock\n".writeScript(to: shop.appendingPathComponent("clock.spot/clock.sh"), toml: "title = 'Clock'")
        try "#!/bin/sh\necho paste\n".writeScript(to: shop.appendingPathComponent("deep/paste.spot/paste.sh"), toml: "title = 'Paste'")
        try shop.appendingPathComponent("clock.spot").signSpot()
        try shop.appendingPathComponent("deep/paste.spot").signSpot()
    }

    private var spots: URL { root.appendingPathComponent("spots", isDirectory: true) }
    private var core: URL { root.appendingPathComponent("core", isDirectory: true) }
    private var shop: URL { root.appendingPathComponent("shop", isDirectory: true) }

    private func run(_ words: [String]) async throws -> CommandAnswer {
        let api = CommandAPI(mac: Mac(), places: places)
        return await (try XCTUnwrap(api.work(for: CommandRequest(arguments: words, folder: root.path))))()
    }

    private func store() -> Store {
        Store(places: places, toast: { [weak self] in self?.toasts.append($0.words) })
    }

    private func installed(_ name: String) -> Bool {
        FileManager.default.fileExists(atPath: spots.appendingPathComponent("\(name).spot/\(name).sh").path)
    }

    func testStoreAddRefusesAFolderAndSaysToImportIt() async throws {
        let added = try await run(["store", "add", shop.path])

        XCTAssertEqual(added.code, 1)
        XCTAssertTrue(added.errors.contains("`openspot store open --file \(shop.path)`"), added.errors)
        XCTAssertFalse(((try? String(contentsOf: places.config.url, encoding: .utf8)) ?? "").contains("stores"))
    }

    func testAnImportOfAFolderListsEachSpotAtAnyDepthAndInstallsOnlyAfterTheReview() async throws {
        let store = store()

        let shown = await store.show(source: shop.path)

        XCTAssertTrue(shown, toasts.joined())
        XCTAssertEqual(store.cards.map(\.id).sorted(), ["clock", "paste"])
        await store.open("clock")
        XCTAssertFalse(installed("clock"))
        XCTAssertEqual(try places.lock.entries(), [])
        await store.installPage()
        XCTAssertTrue(installed("clock"), toasts.joined())
        XCTAssertEqual(try places.lock.entries().map(\.source), [shop.appendingPathComponent("clock.spot").path])
    }

    func testAnImportOfAFolderWithNoSpotIsRefused() async throws {
        let empty = root.appendingPathComponent("empty", isDirectory: true)
        try FileManager.default.createDirectory(at: empty, withIntermediateDirectories: true)
        let store = store()

        let shown = await store.show(source: empty.path)

        XCTAssertFalse(shown)
        XCTAssertTrue(toasts.joined().contains("has no spot folder"), toasts.joined())
    }

    func testStoreUpdateReadsAnImportedFolderNoMore() async throws {
        let store = store()
        _ = await store.show(source: shop.path)
        await store.open("clock")
        await store.installPage()
        XCTAssertTrue(installed("clock"), toasts.joined())
        let later = Date().addingTimeInterval(3600)
        try "#!/bin/sh\necho clock 2\n".writeScript(to: shop.appendingPathComponent("clock.spot/clock.sh"), toml: "title = 'Clock'\ndetail = 'New'")
        _ = try shop.appendingPathComponent("clock.spot").signSpot(at: later)

        let updated = try await run(["store", "update", "clock"])
        let all = try await run(["store", "update"])
        let list = try await run(["store", "list"])
        let reverted = try await run(["store", "revert", "clock"])

        XCTAssertEqual(updated.errors, "Clock did not come from a store, so it takes no update.\n")
        XCTAssertEqual(all.output, "Each spot is up to date.\n")
        XCTAssertEqual(list.code, 0, list.errors)
        XCTAssertEqual(reverted.output, "Clock has no edit to revert.\n", reverted.errors)
        XCTAssertFalse(try String(contentsOf: spots.appendingPathComponent("clock.spot/spot.toml"), encoding: .utf8).contains("New"))
    }
}
