import XCTest
@testable import OpenspotCore

final class SpotInstallTests: XCTestCase {
    private var root: URL!
    private var places: AppPlaces!

    override func setUpWithError() throws {
        root = try temporaryFolder()
        let trash = root.appendingPathComponent("trash", isDirectory: true)
        try FileManager.default.createDirectory(at: trash, withIntermediateDirectories: true)
        places = .test(in: root, network: nil)
        try "#!/bin/sh\n".writeScript(to: source.appendingPathComponent("clock.spot/clock.sh"), toml: "title = 'Clock'")
        try source.appendingPathComponent("clock.spot").signSpot()
        try "#!/bin/sh\npbcopy\n".writeScript(to: source.appendingPathComponent("paste.spot/paste.sh"), toml: "title = 'Paste'\nuses = { power = '' }")
        try source.appendingPathComponent("paste.spot").signSpot()
        try "#!/bin/sh\n".writeScript(to: core.appendingPathComponent("timer.spot/timer.sh"), toml: "title = 'Timer'")
    }

    private var spots: URL { root.appendingPathComponent("spots", isDirectory: true) }
    private var core: URL { root.appendingPathComponent("core", isDirectory: true) }
    private var source: URL { root.appendingPathComponent("friends", isDirectory: true) }

    private var catalog: SpotCatalog {
        SpotCatalog(folder: places.spots, arrangement: places.config.read().arrangement, stores: [StoreSource(url: source)])
    }

    private func install(_ id: String, _ clash: SpotClash? = nil, isConfirmed: Bool = false) async throws -> String {
        let install = try XCTUnwrap(try catalog.install(id, in: places))
        return try await install.run(clash, isConfirmed: isConfirmed)
    }

    private func mine() throws {
        try "#!/bin/sh\necho mine\n".writeScript(to: spots.appendingPathComponent("clock.spot/clock.sh"), toml: "title = 'My clock'")
    }

    private func text(_ path: String) throws -> String {
        try String(contentsOf: spots.appendingPathComponent(path), encoding: .utf8)
    }

    func testInstallCopiesTheFolderOfItsSourceAndLeavesTheSourceAsItIs() async throws {
        let said = try await install("clock")

        XCTAssertEqual(said, "Installed Clock.\n")
        XCTAssertTrue(FileManager.default.fileExists(atPath: spots.appendingPathComponent("clock.spot/clock.sh").path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: source.appendingPathComponent("clock.spot/clock.sh").path))
        XCTAssertEqual(try places.lock.entries().map(\.paths), [["clock.spot"]])
    }

    func testAnInstallFromAnImportedFolderRecordsItsSourceAndNoVersionToUpdateFrom() async throws {
        _ = try await install("clock")

        let entry = try XCTUnwrap(try places.lock.entries().first)
        XCTAssertEqual(entry.source, source.appendingPathComponent("clock.spot").path)
        XCTAssertNil(entry.revision)
    }

    func testInstallMakesTheSpotSearchableAndLeavesItOffThePanel() async throws {
        _ = try await install("clock")

        let arrangement = places.config.read().arrangement
        XCTAssertEqual(arrangement.isOnPanel(of: "clock"), false)
        XCTAssertNotEqual(arrangement.isInSearch(of: "clock"), false)
    }

    func testAnInstallKeepsWhereThePersonPutTheSpotBefore() async throws {
        _ = try places.config.change { $0.arrangement.set(isOnPanel: true, of: "clock") }

        _ = try await install("clock")

        XCTAssertEqual(places.config.read().arrangement.isOnPanel(of: "clock"), true)
    }

    func testASpotThatAsksForTrustIsCopiedOnlyAfterAYes() async throws {
        do {
            _ = try await install("paste")
            XCTFail("an install with a use passed with no yes")
        } catch {
            let said = (error as? SpotError)?.reason ?? ""
            XCTAssertTrue(said.hasPrefix("Paste\n\nUses\npower\n\n"), said)
            XCTAssertFalse(said.contains("Also does"), said)
            XCTAssertTrue(said.contains("Files\npaste.spot/paste.sh\npaste.spot/spot.toml\n\n"), said)
            XCTAssertTrue(said.hasSuffix("Openspot installed nothing. Run `openspot store get paste --yes` to install it."), said)
        }
        XCTAssertFalse(FileManager.default.fileExists(atPath: spots.appendingPathComponent("paste.spot").path))

        _ = try await install("paste", isConfirmed: true)

        XCTAssertTrue(FileManager.default.fileExists(atPath: spots.appendingPathComponent("paste.spot/paste.sh").path))
    }

    func testAProgramOfAViewChangedSinceTheReviewIsNotInstalled() async throws {
        let program = source.appendingPathComponent("clock.spot/face.view")
        try FileManager.default.removeItem(at: source.appendingPathComponent("clock.spot/.openspot"))
        try Data("built".utf8).write(to: program)
        let install = try XCTUnwrap(try catalog.install("clock", in: places))
        try Data("changed".utf8).write(to: program)

        do {
            _ = try await install.run(isConfirmed: true)
            XCTFail("a changed program was installed")
        } catch {
            XCTAssertEqual((error as? SpotError)?.reason, "The file changed after you looked at it, so Openspot added nothing. Open it again to see it.")
        }
        XCTAssertEqual(try places.lock.entries(), [])
    }

    func testACoreSpotNeedsNoInstall() throws {
        XCTAssertNil(try catalog.install("timer", in: places))
    }

    func testTheReviewOfAnInstallShowsItsFilesBeforeItsInstallButtonCopiesThem() async throws {
        let review = try XCTUnwrap(try catalog.install("clock", in: places)).review()
        let sheet = Frame(text: try review.answer(["show"]))

        XCTAssertNil(sheet.parts.first { $0.id == "install" })
        XCTAssertFalse(FileManager.default.fileExists(atPath: spots.appendingPathComponent("clock.spot").path))
        let text = try XCTUnwrap(sheet.parts.first { $0.id == "review" }).control
        guard case .text(let shown, _, _) = text else { return XCTFail("the review shows no text") }
        XCTAssertTrue(shown.contains("clock.spot/clock.sh\n#!/bin/sh\n"), shown)
    }

    func testAnInstallOfAnIDInYourSpotsChangesNothingAndNamesBothWaysOn() async throws {
        try mine()

        do {
            _ = try await install("clock")
            XCTFail("an install over your own spot passed")
        } catch {
            XCTAssertEqual(
                (error as? SpotError)?.reason,
                "Your spots have clock already. Run `openspot store get clock --replace` to move yours to the Trash, or `openspot store get clock --keep-both` to install this one as clock-2."
            )
        }
        XCTAssertEqual(try text("clock.spot/clock.sh"), "#!/bin/sh\necho mine\n")
    }

    func testReplaceMovesYoursToTheTrashAndCopiesTheNewOne() async throws {
        try mine()

        let said = try await install("clock", .replace)

        XCTAssertEqual(said, "Installed Clock.\n")
        XCTAssertEqual(try text("clock.spot/clock.sh"), "#!/bin/sh\n")
        let trashed = try FileManager.default.contentsOfDirectory(atPath: root.appendingPathComponent("trash").path)
        XCTAssertEqual(trashed.map { $0.hasSuffix("-clock.spot") }, [true])
    }

    func testKeepBothInstallsTheNewOneUnderTheNextFreeID() async throws {
        try mine()
        try "#!/bin/sh\n".writeScript(to: spots.appendingPathComponent("clock-2.spot/clock-2.sh"), toml: "title = 'Second clock'")

        let said = try await install("clock", .keepBoth)

        XCTAssertEqual(said, "Installed Clock as clock-3.\n")
        XCTAssertEqual(try text("clock.spot/clock.sh"), "#!/bin/sh\necho mine\n")
        let scan = try SpotsFolder(url: spots).scan()
        XCTAssertEqual(scan.spots.map(\.id).sorted(), ["clock", "clock-2", "clock-3"])
        XCTAssertEqual(scan.spots.first { $0.id == "clock-3" }?.name, "Clock")
        XCTAssertEqual(places.config.read().arrangement.isOnPanel(of: "clock-3"), false)
        XCTAssertEqual(try places.lock.entries().map(\.paths), [["clock-3.spot"]])
    }

    func testKeepBothGivesTheCopyTheIdOfItsFolder() async throws {
        try "#!/bin/sh\n".writeScript(to: source.appendingPathComponent("clock.spot/clock.sh"), toml: "id = 'clock'\ntitle = 'Clock'")
        try source.appendingPathComponent("clock.spot").signSpot()
        try mine()

        _ = try await install("clock", .keepBoth)

        let scan = try SpotsFolder(url: spots).scan()
        XCTAssertEqual(scan.refused, [])
        XCTAssertEqual(scan.spots.map(\.id).sorted(), ["clock", "clock-2"])
        XCTAssertEqual(scan.spots.first { $0.id == "clock-2" }?.name, "Clock")
    }

    func testAnInstallFromTheSourceOfAKeptBothCopyLeavesTheCopy() async throws {
        try "#!/bin/sh\n".writeScript(to: source.appendingPathComponent("clock.spot/clock.sh"), toml: "title = 'Clock'\nuses = { spots = '' }")
        try source.appendingPathComponent("clock.spot").signSpot()
        _ = try await install("clock", isConfirmed: true)
        _ = try await install("clock", .keepBoth, isConfirmed: true)
        _ = try places.lock.remove("clock", from: spots, discard: places.trash)

        do {
            _ = try await install("clock")
            XCTFail("an install with a use passed with no yes")
        } catch {}
        _ = try await install("clock", isConfirmed: true)

        XCTAssertTrue(FileManager.default.fileExists(atPath: spots.appendingPathComponent("clock-2.spot/clock.sh").path))
        XCTAssertEqual(try places.lock.entries().map(\.paths).sorted { $0[0] < $1[0] }, [["clock-2.spot"], ["clock.spot"]])
    }

    func testASpotAddFromTheSourceOfAKeptBothCopyLeavesTheCopy() async throws {
        try "#!/bin/sh\n".writeScript(to: source.appendingPathComponent("clock.spot/clock.sh"), toml: "title = 'Clock'\nuses = { spots = '' }")
        try source.appendingPathComponent("clock.spot").signSpot()
        _ = try await install("clock", isConfirmed: true)
        _ = try await install("clock", .keepBoth, isConfirmed: true)
        _ = try places.lock.remove("clock", from: spots, discard: places.trash)
        let api = CommandAPI(mac: Mac(), places: places)
        let add = { (words: [String]) in await (try XCTUnwrap(api.work(for: CommandRequest(arguments: words, folder: self.root.path))))() }

        let asked = try await add(["spot", "add", source.appendingPathComponent("clock.spot").path])
        let added = try await add(["spot", "add", source.appendingPathComponent("clock.spot").path, "--yes"])

        XCTAssertNotEqual(asked.code, 0, "a spot add with a use passed with no yes")
        XCTAssertEqual(added.code, 0, added.errors)
        XCTAssertTrue(FileManager.default.fileExists(atPath: spots.appendingPathComponent("clock-2.spot/clock.sh").path))
        XCTAssertEqual(Set(try places.lock.entries().map(\.folders)), [["clock-2.spot"], ["clock.spot"]])
    }

    func testAKeptBothCopyMeansItselfByItsOldID() async throws {
        try "#!/bin/sh\n".writeScript(to: source.appendingPathComponent("clock.spot/clock.sh"), toml: "title = 'Clock'\nuses = { spots = '' }")
        try source.appendingPathComponent("clock.spot").signSpot()
        try mine()
        _ = try await install("clock", .keepBoth, isConfirmed: true)

        XCTAssertEqual(places.lock.meant("clock", by: "clock-2"), "clock-2")
        XCTAssertEqual(places.lock.meant("clock", by: "other"), "clock")
    }


}
