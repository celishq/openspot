import XCTest
@testable import OpenspotCore

@MainActor
final class SpotPublishTests: XCTestCase {
    private var root: URL!
    private var places: AppPlaces!
    private var app: FakeRunningApp!

    private var spots: URL { root.appendingPathComponent("spots", isDirectory: true) }
    private var store: URL { root.appendingPathComponent("store", isDirectory: true) }

    override func setUp() async throws {
        root = try temporaryFolder()
        places = .test(["OPENSPOT_CONFIG": root.appendingPathComponent("config").path, "OPENSPOT_SPOTS": spots.path])
        app = FakeRunningApp()
        try "#!/bin/sh\necho 'title=Cups'\n".writeScript(to: spots.appendingPathComponent("cups.spot/cups.sh"), toml: "title = 'Cups'")
    }

    private func call(_ words: [String], app: FakeRunningApp? = nil) async throws -> CommandAnswer {
        let api = CommandAPI(mac: Mac(), places: places, app: app ?? self.app)
        return await (try XCTUnwrap(api.work(for: CommandRequest(arguments: words, folder: root.path))))()
    }

    private func signIn() throws {
        try places.account.keep(AccountRecord(key: DemoAccount.alice.key(), isBackedUp: true, handle: "alice"))
    }

    func testPublishWritesTheSignedSpotIntoTheStoreAndLeavesTheAuthorsFolderWithNoProof() async throws {
        try signIn()

        let first = try await call(["spot", "publish", "cups", store.path])
        let again = try await call(["spot", "publish", "cups", store.path])
        try "#!/bin/sh\necho 'title=More cups'\n".writeScript(to: spots.appendingPathComponent("cups.spot/cups.sh"))
        let changed = try await call(["spot", "publish", "cups", store.path])

        XCTAssertEqual(first.code, 0, first.errors)
        XCTAssertTrue(first.output.hasPrefix("Published Cups Version 1, signed by @alice"), first.output)
        XCTAssertTrue(again.output.hasPrefix("Published Cups Version 1"), again.output)
        XCTAssertTrue(changed.output.hasPrefix("Published Cups Version 2"), changed.output)
        let proof = try SpotPackage(contentsOf: store.appendingPathComponent("cups.spot")).checkedProof()
        XCTAssertEqual(proof.version, 2)
        XCTAssertEqual(places.proofs.read(account: proof.owner.id, spot: proof.last.spot), proof)
        XCTAssertFalse(FileManager.default.fileExists(atPath: spots.appendingPathComponent("cups.spot/\(SpotProof.folder)").path))
        XCTAssertEqual(Manifest(folder: spots.appendingPathComponent("cups.spot")).main, "cups.sh")
        XCTAssertEqual(Manifest(folder: spots.appendingPathComponent("cups.spot")).id, "cups")
        XCTAssertEqual(proof.last.spot, "cups")
        let asked = await app.asked
        XCTAssertEqual(asked, ["sign your spot", "sign your spot"])
    }

    func testPublishOfARefusedSpotSaysWhyTheScanRefusedIt() async throws {
        try signIn()
        try "#!/bin/sh\n".writeScript(to: spots.appendingPathComponent("later.spot/later.sh"), toml: "title = 'Later'\nprotocol = 99")
        let refusal = "Later is written for protocol 99, and this Openspot runs protocol \(Manifest.protocolMajor). Update Openspot."

        let byFolder = try await call(["spot", "publish", spots.appendingPathComponent("later.spot").path, store.path])
        let byID = try await call(["spot", "publish", "later", store.path])

        XCTAssertEqual(byFolder.errors, "Openspot can't publish later: \(refusal)\n")
        XCTAssertEqual(byID.errors, "Openspot can't publish later: \(refusal)\n")
        XCTAssertFalse(FileManager.default.fileExists(atPath: store.path))
    }

    func testPublishShipsTheTestsSignedAndKeepsThemInTheAuthorsFolder() async throws {
        try signIn()
        try "#!/bin/sh\necho 'title=Cups'\n".writeScript(to: spots.appendingPathComponent("cups.spot/cups.sh"), toml: "title = 'Cups'\ntest = 'sh tests/run.sh'")
        try "#!/bin/sh\ntrue\n".writeScript(to: spots.appendingPathComponent("cups.spot/tests/run.sh"))

        let answer = try await call(["spot", "publish", "cups", store.path])
        let inPlace = try await call(["spot", "publish", "cups", spots.path])

        XCTAssertEqual(answer.code, 0, answer.errors)
        XCTAssertEqual(inPlace.code, 0, inPlace.errors)
        XCTAssertTrue(FileManager.default.fileExists(atPath: store.appendingPathComponent("cups.spot/tests/run.sh").path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: spots.appendingPathComponent("cups.spot/tests/run.sh").path))
        let proof = try SpotPackage(contentsOf: store.appendingPathComponent("cups.spot")).checkedProof()
        XCTAssertTrue(proof.last.files.contains { $0.path == "tests/run.sh" }, "\(proof.last.files.map(\.path))")
    }

    func testPublishRunsTheTestsFirstAndPublishesNothingWhenTheyFail() async throws {
        try signIn()
        try "#!/bin/sh\necho 'title=Cups'\n".writeScript(to: spots.appendingPathComponent("cups.spot/cups.sh"), toml: "title = 'Cups'\ntest = 'echo two cups short >&2; exit 1'")

        let answer = try await call(["spot", "publish", "cups", store.path])

        XCTAssertEqual(answer.code, 1)
        XCTAssertEqual(answer.errors, "The tests of Cups failed: two cups short\n")
        XCTAssertFalse(FileManager.default.fileExists(atPath: store.path))
        let asked = await app.asked
        XCTAssertEqual(asked, [])
    }

    func testPublishRunsTheTestsAfterTheBuild() async throws {
        try signIn()
        let script = spots.appendingPathComponent("cups.spot/cups.sh")
        try "#!/bin/sh\necho 'title=Cups'\n".writeScript(to: script, toml: "title = 'Cups'\nbuild = 'touch built'\ntest = 'test -f built'")
        try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSinceNow: -3600)], ofItemAtPath: script.path)

        let answer = try await call(["spot", "publish", "cups", store.path])

        XCTAssertEqual(answer.code, 0, answer.errors)
    }

    func testPublishAfterAnotherToolchainBuiltTheSameSourceKeepsTheVersionAndShipsTheSignedProgram() async throws {
        try signIn()
        try await buildCups(source: "Cups", toolchain: 1)
        let first = try await call(["spot", "publish", "cups", store.path])
        try await buildCups(source: "Cups", toolchain: 2)
        let again = try await call(["spot", "publish", "cups", store.path])
        let package = try SpotPackage(contentsOf: store.appendingPathComponent("cups.spot"))
        try await buildCups(source: "More cups", toolchain: 2)
        let changed = try await call(["spot", "publish", "cups", store.path])

        XCTAssertTrue(first.output.hasPrefix("Published Cups Version 1"), first.output + first.errors)
        XCTAssertTrue(again.output.hasPrefix("Published Cups Version 1"), again.output + again.errors)
        XCTAssertEqual(try package.checkedProof().version, 1)
        XCTAssertEqual(package.text(of: "cups", in: "cups.spot"), "#!/bin/sh\necho 'title=Cups'\n# toolchain 1")
        XCTAssertEqual(try String(contentsOf: spots.appendingPathComponent("cups.spot/cups"), encoding: .utf8), "#!/bin/sh\necho 'title=More cups'\n# toolchain 2")
        XCTAssertTrue(changed.output.hasPrefix("Published Cups Version 2"), changed.output + changed.errors)
    }

    private func buildCups(source: String, toolchain: Int) async throws {
        let folder = spots.appendingPathComponent("cups.spot")
        try? FileManager.default.removeItem(at: folder)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let compiler = root.appendingPathComponent("toolchain")
        try "# toolchain \(toolchain)".write(to: compiler, atomically: true, encoding: .utf8)
        try "main = 'cups'\nbuild = \"cat cups.src '\(compiler.path)' > cups; chmod +x cups\"\ntitle = 'Cups'\n"
            .write(to: folder.appendingPathComponent(Manifest.fileName), atomically: true, encoding: .utf8)
        try "#!/bin/sh\necho 'title=\(source)'\n".write(to: folder.appendingPathComponent("cups.src"), atomically: true, encoding: .utf8)
        let build = try await call(["spot", "build", "cups"])
        XCTAssertEqual(build.code, 0, build.errors)
    }

    func testPublishNeedsAnAccountAndTheApp() async throws {
        let none = try await call(["spot", "publish", "cups", store.path])
        let api = CommandAPI(mac: Mac(), places: places)
        let noApp = await (try XCTUnwrap(api.work(for: CommandRequest(arguments: ["spot", "publish", "cups", store.path], folder: root.path))))()

        XCTAssertEqual(none.errors, "This Mac has no account to sign Cups. Share a spot once in the panel to make one.\n")
        XCTAssertEqual(noApp.code, 3)
        XCTAssertFalse(FileManager.default.fileExists(atPath: store.path))
    }

    func testAnInstallFromAnImportedFolderAndASpotAddOfAFolderTakeAnUnsignedSpot() async throws {
        let friends = root.appendingPathComponent("friends", isDirectory: true)
        try "#!/bin/sh\n".writeScript(to: friends.appendingPathComponent("clock.spot/clock.sh"), toml: "title = 'Clock'")
        let catalog = SpotCatalog(folder: places.spots, arrangement: places.config.read().arrangement, stores: [StoreSource(url: friends)])

        let install = try XCTUnwrap(try catalog.install("clock", in: places))
        var refusal: String?
        do { _ = try await install.run(isConfirmed: true) } catch { refusal = (error as? SpotError)?.reason }
        let added = try await call(["spot", "add", friends.appendingPathComponent("clock.spot").path, "--yes"])

        XCTAssertNil(refusal)
        XCTAssertEqual(added.code, 0, added.errors)
    }

    func testASpotAddOfAnUnsignedGitRepositoryAsksAndThenAddsIt() async throws {
        let repo = try GitRepo(at: root.appendingPathComponent("sources/coffee"))
        try repo.commit(["coffee.sh": "#!/bin/sh\necho one\n", "spot.toml": "main = 'coffee.sh'\ntitle = 'Coffee'"], isSigned: false)

        let asked = try await call(["spot", "add", repo.url.path])
        let answer = try await call(["spot", "add", repo.url.path, "--yes"])

        XCTAssertEqual(asked.code, 1)
        XCTAssertTrue(asked.errors.hasPrefix("No one signed it, so add it only if you trust where it came from."), asked.errors)
        XCTAssertEqual(answer.code, 0, answer.errors)
    }
}
