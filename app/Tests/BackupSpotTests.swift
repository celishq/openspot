import XCTest
@testable import OpenspotCore

final class BackupSpotTests: BuiltInCase {
    private var folder: URL!

    override func setUp() async throws {
        try await super.setUp()
        folder = root.appendingPathComponent("home/Backups", isDirectory: true)
        try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        try Data("[keys]".utf8).write(to: root.appendingPathComponent("config.toml"))
    }

    private var backup: Spot {
        get throws {
            try spot("backup")
        }
    }

    private func made(_ name: String, at made: String, mac: String = "Studio") throws {
        let package = folder.appendingPathComponent("\(name).openspot-backup", isDirectory: true)
        try FileManager.default.createDirectory(at: package, withIntermediateDirectories: true)
        try Data("{\"format\":1,\"made\":\"\(made)\",\"version\":\"1.2.3\",\"mac\":\"\(mac)\"}".utf8).write(to: package.appendingPathComponent("backup.json"))
    }

    private var kept: [String] {
        ((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []).filter { $0.hasSuffix(".openspot-backup") }
    }

    func testItIsFoundInSearchAndLeavesThePanel() throws {
        let spot = try backup
        let defaults = Config(text: try String(contentsOf: repoSpots.deletingLastPathComponent().appendingPathComponent("app/defaults.toml"), encoding: .utf8))

        XCTAssertEqual(spot.name, "Backup")
        XCTAssertEqual(defaults.arrangement.isOnPanel(of: spot.id), false)
        XCTAssertNotEqual(defaults.arrangement.isInSearch(of: spot.id), false)
    }

    func testWithNoFolderThePageOffersToChooseOne() async throws {
        let page = try await backup.items(timeout: 60)

        XCTAssertEqual(page.tree.node("bar")?.children, ["backup", "folder"])
        XCTAssertEqual(page.parts.first { $0.id == "folder" }?.title, "Choose Folder…")
        XCTAssertEqual(page.items.map(\.run), [])
    }

    func testThePageListsTheBackupsInTheFolderNewestFirstByWhatEachHolds() async throws {
        try made("Openspot old", at: "2026-11-02T09:00:00Z", mac: "Air")
        try made("Openspot new", at: "2026-12-10T12:30:00Z")

        let page = try await TestSettings.with(["folder": folder.path]) { try await self.backup.items(timeout: 60) }

        XCTAssertEqual(page.items.map(\.run), ["Openspot new.openspot-backup", "Openspot old.openspot-backup"])
        XCTAssertEqual(page.items.map(\.subtitle), ["From Studio · Openspot 1.2.3", "From Air · Openspot 1.2.3"])
        XCTAssertEqual(page.parts.first { $0.id == "folder" }?.title, "Change Folder…")
        XCTAssertEqual(try backup.action("restore").confirm, "Restoring this backup.")
    }

    func testBackUpNowWritesABackupIntoTheFolder() async throws {
        let page = try await TestSettings.with(["folder": folder.path]) { try await self.backup.answer("backup", timeout: 60) }

        XCTAssertEqual(kept.count, 1)
        XCTAssertEqual(page.items.count, 1)
    }

    func testBackUpNowKeepsTheNumberOfBackupsYouSet() async throws {
        try made("Openspot old", at: "2026-11-02T09:00:00Z")
        try made("Openspot older", at: "2026-10-02T09:00:00Z")

        let page = try await TestSettings.with(["folder": folder.path, "keep": "2"]) { try await self.backup.answer("backup", timeout: 60) }

        XCTAssertEqual(page.items.count, 2)
        XCTAssertFalse(kept.contains("Openspot older.openspot-backup"))
    }

    func testAScheduleBacksUpOnlyWhenItIsOnAndDue() async throws {
        try await TestSettings.with(["folder": folder.path, "auto": "Never"]) { try await self.backup.perform("schedule", timeout: 60) }
        XCTAssertEqual(kept.count, 0)

        try await TestSettings.with(["folder": folder.path, "auto": "Daily"]) { try await self.backup.perform("schedule", timeout: 60) }
        XCTAssertEqual(kept.count, 1)

        try await TestSettings.with(["folder": folder.path, "auto": "Weekly"]) { try await self.backup.perform("schedule", timeout: 60) }
        XCTAssertEqual(kept.count, 1)
    }
}
