import XCTest
@testable import OpenspotCore

final class BackupTests: XCTestCase {
    private var state: URL!
    private var folder: URL!
    private var trash: URL!
    private let facts = BackupFacts(made: Date(timeIntervalSince1970: 1_800_000_000), version: "1.2.3", mac: "Studio")

    override func setUpWithError() throws {
        state = try temporaryFolder()
        folder = try temporaryFolder()
        trash = try temporaryFolder()
    }

    private func write(_ text: String, to path: String, in root: URL? = nil) throws {
        let file = (root ?? state).appendingPathComponent(path)
        try FileManager.default.createDirectory(at: file.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(text.utf8).write(to: file)
    }

    private func read(_ path: String, in root: URL? = nil) -> String? {
        try? String(contentsOf: (root ?? state).appendingPathComponent(path), encoding: .utf8)
    }

    private func appState(of folder: URL) -> AppState {
        AppState(places: .test(["OPENSPOT_CONFIG": folder.path], trash: { [trash] url in
            try FileManager.default.moveItem(at: url, to: trash!.appendingPathComponent(UUID().uuidString))
        }))
    }

    private func moveToTrash(_ url: URL) throws {
        try FileManager.default.moveItem(at: url, to: trash.appendingPathComponent(UUID().uuidString))
    }

    func testABackupKeepsTheStateAndLeavesTheLogsTheClipboardAndTheLocks() throws {
        try write("[keys]", to: "config.toml")
        try write("title = \"Tea\"", to: "spots/tea.spot/spot.toml")
        try write("kept", to: "data/tea/notes.txt")
        try write("log", to: "logs/tea.log")
        try write("copy", to: "Clipboard/blocks/a.png")
        try write("", to: ".config.toml.lock")

        let backup = try appState(of: state).backup(into: folder, facts: facts)

        XCTAssertEqual(backup.url.deletingLastPathComponent().standardizedFileURL, folder.standardizedFileURL)
        XCTAssertEqual(backup.url.pathExtension, "openspot-backup")
        XCTAssertEqual(read("config.toml", in: backup.url), "[keys]")
        XCTAssertEqual(read("spots/tea.spot/spot.toml", in: backup.url), "title = \"Tea\"")
        XCTAssertEqual(read("data/tea/notes.txt", in: backup.url), "kept")
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: backup.url.path).sorted(), ["backup.json", "config.toml", "data", "spots"])
        XCTAssertEqual(try backup.facts(), facts)
    }

    func testABackupIntoAFolderOfTheStateLeavesItselfOut() throws {
        try write("[keys]", to: "config.toml")
        try write("kept", to: "home/notes.txt")
        let inside = state.appendingPathComponent("home/Backups", isDirectory: true)
        try FileManager.default.createDirectory(at: inside, withIntermediateDirectories: true)

        let backup = try appState(of: state).backup(into: inside, facts: facts)

        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: backup.url.path).sorted(), ["backup.json", "config.toml"])
    }

    func testTwoBackupsInOneMomentKeepBoth() throws {
        try write("[keys]", to: "config.toml")

        let first = try appState(of: state).backup(into: folder, facts: facts)
        let second = try appState(of: state).backup(into: folder, facts: facts)

        XCTAssertNotEqual(first.url, second.url)
        XCTAssertEqual(read("config.toml", in: second.url), "[keys]")
    }

    func testKeepMovesTheOldestBackupsToTheTrashAndLeavesOtherFiles() throws {
        try write("[keys]", to: "config.toml")
        try write("mine", to: "notes.txt", in: folder)
        let made = (1...4).map { day in
            try? appState(of: state).backup(into: folder, facts: BackupFacts(made: Date(timeIntervalSince1970: Double(day) * 86_400), version: "1", mac: "Studio"))
        }

        try Backup.keep(2, in: folder, trash: moveToTrash)

        let left = try FileManager.default.contentsOfDirectory(atPath: folder.path).sorted()
        XCTAssertEqual(left, (["notes.txt"] + made[2...].compactMap { $0?.url.lastPathComponent }).sorted())
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: trash.path).count, 2)
    }

    func testKeepTellsTwoBackupsOfOneSecondApartByTheirNames() throws {
        try write("[keys]", to: "config.toml")
        let made = try (1...10).map { _ in try appState(of: state).backup(into: folder, facts: facts) }

        try Backup.keep(1, in: folder, trash: moveToTrash)

        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: folder.path), [made[9].url.lastPathComponent])
    }

    func testARestoreReplacesTheStateAndKeepsTheLogs() throws {
        try write("[old]", to: "config.toml")
        try write("old", to: "data/coffee/notes.txt")
        try write("log", to: "logs/coffee.log")
        let other = try temporaryFolder()
        try write("[new]", to: "config.toml", in: other)
        try write("new", to: "data/tea/notes.txt", in: other)
        let backup = try appState(of: other).backup(into: folder, facts: facts)

        try appState(of: state).restore(backup)

        XCTAssertEqual(read("config.toml"), "[new]")
        XCTAssertEqual(read("data/tea/notes.txt"), "new")
        XCTAssertNil(read("data/coffee/notes.txt"))
        XCTAssertNil(read("backup.json"))
        XCTAssertEqual(read("logs/coffee.log"), "log")
        XCTAssertEqual(try FileManager.default.contentsOfDirectory(atPath: trash.path).count, 2)
    }

    func testABackupOfANewerOpenspotIsRefused() throws {
        try write("{\"format\":2,\"made\":\"2027-01-15T08:00:00Z\",\"version\":\"9.0\",\"mac\":\"Studio\"}", to: "Later.openspot-backup/backup.json", in: folder)

        let backup = Backup(url: folder.appendingPathComponent("Later.openspot-backup"))

        XCTAssertThrowsError(try backup.facts()) { error in
            XCTAssertEqual((error as? SpotError)?.reason, "This backup comes from a newer Openspot. Update Openspot, then restore it.")
        }
    }

    func testAKeyOfANewerOpenspotIsSkipped() throws {
        try write("{\"format\":1,\"made\":\"2027-01-15T08:00:00Z\",\"version\":\"1.3\",\"mac\":\"Studio\",\"secrets\":true}", to: "Later.openspot-backup/backup.json", in: folder)

        let facts = try Backup(url: folder.appendingPathComponent("Later.openspot-backup")).facts()

        XCTAssertEqual(facts.version, "1.3")
    }

    func testAFolderWithNoFactsIsNoBackup() throws {
        try write("[keys]", to: "Other/config.toml", in: folder)

        XCTAssertThrowsError(try Backup(url: folder.appendingPathComponent("Other")).facts()) { error in
            XCTAssertEqual((error as? SpotError)?.reason, "Other isn't a backup of Openspot. Choose a file that ends in .openspot-backup.")
        }
    }
}
