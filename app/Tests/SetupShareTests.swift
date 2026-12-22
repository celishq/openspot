import XCTest
@testable import OpenspotCore

@MainActor
final class SetupShareTests: XCTestCase {
    private var root: URL!
    private var places: AppPlaces!
    private let app = FakeRunningApp()

    private var spots: URL { root.appendingPathComponent("spots", isDirectory: true) }
    private var file: URL { root.appendingPathComponent("Work.setup") }

    override func setUp() async throws {
        root = try temporaryFolder()
        places = .test(["OPENSPOT_CONFIG": root.appendingPathComponent("config").path, "OPENSPOT_SPOTS": spots.path])
        for (name, more) in [("agenda", "\n[bindings]\nnews = { spot = 'rss' }"), ("rss", ""), ("pen", "")] {
            try "#!/bin/sh\necho 'title=\(name)'\n".writeScript(to: spots.appendingPathComponent("\(name).spot/\(name).sh"), toml: "title = '\(name.capitalized)'\n\(more)")
        }
    }

    private func call(_ words: String...) async throws -> CommandAnswer {
        let api = CommandAPI(mac: Mac(theme: Repo.theme), places: places, app: app)
        return await (try XCTUnwrap(api.work(for: CommandRequest(arguments: words, folder: root.path))))()
    }

    private func signIn() throws {
        try places.account.keep(AccountRecord(key: DemoAccount.alice.key(), isBackedUp: true, handle: "alice"))
    }

    private func makeWork() async throws {
        _ = try await call("setup", "new", "Work")
        try places.config.change { config in
            config.arrangement.set(isOnPanel: true, of: "agenda")
            config.set(setting: "calendar", of: "agenda", to: "private-calendar")
            config.set(setting: "enabled", of: "pen", to: "false")
            config.set(setting: "enabled", of: "rss", to: "false")
            config.set(columns: 8)
            config.assign(Trigger(text: "ctrl+option+a"), to: "agenda", act: .open)
            config.set(theme: "Dusk")
        }
        try places.secrets.keep("secret" + "-of-agenda", key: "token", of: "agenda")
        let theme = root.appendingPathComponent("config/themes/Dusk.theme/theme.toml")
        try FileManager.default.createDirectory(at: theme.deletingLastPathComponent(), withIntermediateDirectories: true)
        try "[dark]\nfill = 0.3\n".write(to: theme, atomically: true, encoding: .utf8)
    }

    func testTheFileHoldsThePanelTheThemeAndEachSignedSpotAndNoValueOfThePerson() async throws {
        try signIn()
        try await makeWork()

        let answer = try await call("setup", "share", "Work", file.path)
        XCTAssertEqual(answer.code, 0, answer.errors)
        XCTAssertTrue(answer.output.hasPrefix("Shared the setup Work, with Agenda and Rss, to \(file.path).\n"), answer.output)
        let read = try SetupFile(contentsOf: file)

        XCTAssertEqual(read.name, "Work")
        XCTAssertEqual(read.parts.map(\.id), ["agenda", "rss"])
        XCTAssertEqual(try read.parts.map { try $0.package.get().checkedProof().last.handle }, ["alice", "alice"])
        XCTAssertEqual(read.setup.panel.columns, 8)
        XCTAssertEqual(read.setup.arrangement.isOnPanel(of: "agenda"), true)
        XCTAssertEqual(read.setup.keys.map(\.trigger.text), ["ctrl+option+a"])
        XCTAssertEqual(read.setup.settings, [KeptSetting(spot: "rss", key: "enabled", value: "false")])
        XCTAssertEqual(read.setup.theme, "Dusk")
        XCTAssertEqual(read.theme, "[dark]\nfill = 0.3\n")
        let asked = await app.asked
        XCTAssertEqual(asked, ["sign the spots of your setup"])
    }

    func testADryRunListsWhatIsSentAndWritesNothing() async throws {
        try await makeWork()

        let answer = try await call("setup", "share", "Work", file.path, "--dry-run", "--without", "rss")

        XCTAssertEqual(answer.output.split(separator: "\n").filter { $0.hasPrefix("item=") }, ["item=agenda"])
        XCTAssertFalse(FileManager.default.fileExists(atPath: file.path))
    }

    func testADryRunWorksInAShowAndAShareDoesNot() {
        let read = ["OPENSPOT_ID": "openspot/setups"]

        XCTAssertEqual(CommandLineCall(arguments: ["setup", "share", "Work", "--dry-run"], environment: read, reason: "sheet")?.value as? SetupCall, .share("Work", to: nil, without: [], isDryRun: true))
        XCTAssertEqual(CommandLineCall(arguments: ["setup", "share", "Work"], environment: read, reason: "sheet")?.value as? CallFault, .refused("`openspot setup share` writes a file, so it cannot run in a show. Run it from a pick or an action."))
    }

    func testASpotLeftOutLeavesNoTrace() async throws {
        try signIn()
        try await makeWork()

        let answer = try await call("setup", "share", "Work", "--without", "agenda", "--without", "rss")
        XCTAssertEqual(answer.code, 0, answer.errors)
        let read = try SetupFile(contentsOf: file)

        XCTAssertEqual(read.parts.map(\.id), [])
        XCTAssertFalse(Config(read.setup).text.contains("agenda"), Config(read.setup).text)
    }

    func testWithNoAccountItSaysWhatToDo() async throws {
        try await makeWork()

        let answer = try await call("setup", "share", "Work", file.path)

        XCTAssertEqual(answer.code, 1)
        XCTAssertTrue(answer.errors.contains("--without agenda"), answer.errors)
        XCTAssertFalse(FileManager.default.fileExists(atPath: file.path))
    }

    func testAFileThatIsThereIsNeverReplaced() async throws {
        try signIn()
        try await makeWork()
        try "mine".write(to: file, atomically: true, encoding: .utf8)

        let answer = try await call("setup", "share", "Work")

        XCTAssertEqual(answer.code, 1)
        XCTAssertEqual(try String(contentsOf: file, encoding: .utf8), "mine")
    }

    func testAChangedSpotIsReadAsAFaultAndTheRestStays() async throws {
        try signIn()
        try await makeWork()
        _ = try await call("setup", "share", "Work", file.path)
        let zip = try XCTUnwrap(try ZipFile(contentsOf: file))
        let files = try zip.entries.map { entry in
            SpotPackage.File(path: entry.path, isExecutable: false, contents: entry.path == "spots/rss.spot" ? Data("broken".utf8) : try zip.contents(of: entry))
        }
        try ZipFile.data(of: files).write(to: file)

        let read = try SetupFile(contentsOf: file)

        XCTAssertEqual(read.parts.map { (try? $0.package.get()) != nil }, [true, false])
    }
}
