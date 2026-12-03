import XCTest
@testable import OpenspotCore

final class AppDataTests: XCTestCase {
    private var home: URL!
    private var trash: URL!
    private var suite: String!
    private var defaults: UserDefaults!
    private var other: UserDefaults!

    override func setUpWithError() throws {
        home = try temporaryFolder()
        trash = try temporaryFolder()
        suite = "openspot-app-data-\(UUID().uuidString)"
        defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        other = try XCTUnwrap(UserDefaults(suiteName: suite + "-other"))
    }

    override func tearDown() {
        defaults.removePersistentDomain(forName: suite)
        other.removePersistentDomain(forName: suite + "-other")
    }

    private func places(_ environment: [String: String]) -> AppPlaces {
        AppPlaces(environment: environment, home: home, defaults: defaults, trash: { [trash] url in
            try FileManager.default.moveItem(at: url, to: trash!.appendingPathComponent(UUID().uuidString))
        }, defaultConfig: nil)
    }

    private func write(_ path: String) throws -> URL {
        let file = home.appendingPathComponent(path)
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data("kept".utf8).write(to: file)
        return file
    }

    private func exists(_ url: URL) -> Bool {
        FileManager.default.fileExists(atPath: url.path)
    }

    func testAMacOfARelease() {
        let config = home.appendingPathComponent(".config/openspot", isDirectory: true)

        let data = AppData(places: places([:]), bundle: "dev.openspot")

        XCTAssertEqual(data.folders.map(\.path), [
            config.path,
            home.appendingPathComponent("Library/Caches/openspot").path,
            SwiftProgram.folder(of: config, in: home.appendingPathComponent("Library/Caches/dev.openspot/swift")).path,
            home.appendingPathComponent("Library/Caches/dev.openspot").path
        ])
    }

    func testABuildWithItsOwnConfigLeavesTheCachesOfTheRelease() {
        let config = home.appendingPathComponent("state", isDirectory: true)

        let data = AppData(places: places(["OPENSPOT_CONFIG": config.path]), bundle: "openspot.celis.ai.dev")

        XCTAssertEqual(data.folders.map(\.path), [
            config.path,
            SwiftProgram.folder(of: config, in: home.appendingPathComponent("Library/Caches/dev.openspot/swift")).path,
            home.appendingPathComponent("Library/Caches/openspot.celis.ai.dev").path
        ])
    }

    func testAConfigThatHoldsTheHomeOrTheAppIsLeft() throws {
        let app = home.appendingPathComponent("Applications/Openspot.app", isDirectory: true)
        let link = try temporaryFolder().appendingPathComponent("config")
        try FileManager.default.createSymbolicLink(at: link, withDestinationURL: home)

        let configs = [home.path, home.path + "/", home.deletingLastPathComponent().path, "/", link.path, home.appendingPathComponent("Applications").path]

        for config in configs {
            let folders = AppData(places: places(["OPENSPOT_CONFIG": config]), bundle: "openspot.celis.ai.dev", app: app).folders
            let held = folders.map { $0.resolvingSymlinksInPath().path }.filter { folder in
                [home, app].contains { $0.resolvingSymlinksInPath().path == folder || $0.resolvingSymlinksInPath().path.hasPrefix(folder + "/") }
            }
            XCTAssertEqual(held, [], config)
        }
    }

    func testForgetMovesEachPlaceToTheTrashAndEmptiesTheDefaultsAndTheKeys() throws {
        let config = home.appendingPathComponent("state", isDirectory: true)
        let swift = SwiftProgram.folder(of: config, in: home.appendingPathComponent("Library/Caches/dev.openspot/swift"))
        let gone = try [
            write("state/config.toml"), write("state/spots/notes.spot/spot.toml"), write("state/data/notes/list"),
            write("Library/Caches/dev.openspot/swift/\(swift.lastPathComponent)/clock"), write("Library/Caches/openspot.celis.ai.dev/pictures/a.png")
        ]
        let kept = try [
            write("Library/Caches/dev.openspot/swift/other/clock"), write("Library/Caches/openspot/spots/a"),
            write(".config/openspot/config.toml"), write("state-copy/config.toml")
        ]
        let keychain = try temporaryFolder()
        let account = AccountStore(file: keychain.appendingPathComponent("account"))
        try account.keyMadeOnce()
        let secrets = SecretStore(file: keychain.appendingPathComponent("secrets.json"))
        try secrets.keep("a-long-secret", key: "token", of: "notes")
        defaults.set(["a"], forKey: "recent.notes")
        other.set(true, forKey: "kept")
        let made = AppData(places: places(["OPENSPOT_CONFIG": config.path]), bundle: "openspot.celis.ai.dev")

        try AppData(folders: made.folders, defaults: defaults, account: account, secrets: secrets, trash: made.trash).forget()

        XCTAssertEqual(gone.filter(exists), [])
        XCTAssertEqual(kept.filter { !exists($0) }, [])
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: trash.path).count, 3)
        XCTAssertNil(try account.record())
        XCTAssertEqual(try SecretStore(file: keychain.appendingPathComponent("secrets.json")).read(), [:])
        XCTAssertNil(defaults.object(forKey: "recent.notes"))
        XCTAssertEqual(other.bool(forKey: "kept"), true)
    }

    func testForgetOfANewMacChangesNothing() throws {
        let config = home.appendingPathComponent("state", isDirectory: true)

        try AppData(places: places(["OPENSPOT_CONFIG": config.path]), bundle: "openspot.celis.ai.dev").forget()

        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: trash.path), [])
        XCTAssertFalse(exists(config))
    }
}
