import XCTest
@testable import OpenspotCore

@MainActor
final class ShortcutPageTests: PanelCase {
    private static let page = "openspot/shortcut"

    private var socket: CommandSocket?

    override var folderName: String {
        "sp-\(UUID().uuidString.prefix(8))"
    }

    override var runEnvironment: [String: String] {
        super.runEnvironment.merging(environment.merging(["PATH": "\(tools.path):/usr/bin:/bin"]) { _, new in new }) { _, new in new }
    }

    private var tools: URL {
        folder.appendingPathComponent("tools", isDirectory: true)
    }

    override func setUp() async throws {
        try await super.setUp()
        for folder in [core.appendingPathComponent("openspot.spot"), tools, configFolder] {
            try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        }
        let repoSpots = Repo.root.appendingPathComponent("core")
        for file in ["openspot.spot/shortcut.sh", "openspot.spot/spot.toml"] {
            try FileManager.default.createSymbolicLink(at: core.appendingPathComponent(file), withDestinationURL: repoSpots.appendingPathComponent(file))
        }
        try BuiltClient.copy(to: tools.appendingPathComponent("openspot"))
        socket = CommandSocket(folder: configFolder, api: CommandAPI(mac: Mac(), places: model.files, app: ModelApp(model: model), runs: model.runs))
        try script("notes", toml: "title = 'Notes'\n[actions.today]\ntitle = 'Today'", "true")
        await model.reload()
    }

    override func tearDown() async throws {
        socket?.close()
        try await super.tearDown()
    }

    private var keyField: SpotPart? {
        model.openParts?.parts.first { $0.id == "key" }
    }

    private var kept: [GlobalKey] {
        model.files.config.read().keys
    }

    func testAnActionWithNoShortcutRecordsOneAtOnceAndReturnKeepsIt() async throws {
        XCTAssertTrue(model.changeSetting("key.today", of: "notes"))
        try await wait("the recording") { self.model.openSheetID == Self.page && self.model.recording == "key" }
        XCTAssertEqual(model.flow.current?.route, "notes/key.today")
        XCTAssertEqual(model.openParts?.parts.first { $0.id == "guide.detail" }?.title, "They run Today from any app.")

        model.record(code: 17, modifiers: .option)
        try await wait("the keys") { self.keyField?.value == "option+t" && self.model.runsByID[Self.page]?.calls.isEmpty == true && self.model.openParts?.selectedPart?.id == "save" }
        XCTAssertEqual(kept, [])
        XCTAssertTrue(model.handleKey(ActionKey(name: "return")))

        try await wait("the kept shortcut") { self.kept.map(\.trigger.text) == ["option+t"] }
        XCTAssertEqual(kept.first?.act, .command("today"))
        try await wait("the closed page") { self.model.openSheetID == nil }
        let page = try XCTUnwrap(model.runsByID[Self.page])
        page.show(need: .change)
        try await wait("the read of the closed page") { page.calls.isEmpty }
        XCTAssertNil(page.failure)
    }

    func testAnActionWithAShortcutShowsItFirst() async throws {
        try model.files.config.change { $0.assign(Trigger(text: "option+k"), to: "notes", act: .command("today")) }
        await model.reload()

        XCTAssertTrue(model.changeSetting("key.today", of: "notes"))

        try await wait("the keys") { self.keyField?.value == "option+k" }
        XCTAssertNil(model.recording)
    }

    func testKeysThatAnotherActionHasNameItAndCanStillBeKept() async throws {
        try script("cup", toml: "title = 'Cup'\n[actions.hold]\ntitle = 'Hold'", "true")
        try model.files.config.change { $0.assign(Trigger(text: "shift+option+k"), to: "cup", act: .command("hold")) }
        await model.reload()
        XCTAssertTrue(model.changeSetting("key.today", of: "notes"))
        try await wait("the recording") { self.model.recording == "key" }
        try await wait("the taken keys") { !self.model.keys.taken.all.isEmpty }

        model.record(code: 40, modifiers: [.option, .shift])
        XCTAssertEqual(model.keys.status, KeyStatus(words: "⌥⇧K runs Cup · Hold.", isTaken: true))
        try await wait("the keys") { self.model.openParts?.selectedPart?.id == "save" }
        XCTAssertTrue(model.handleKey(ActionKey(name: "return")))

        try await wait("the kept shortcut") { self.kept.filter { $0.trigger == Trigger(text: "shift+option+k") }.count == 2 }
    }

    func testKeysThatAnActionOfTheSameSpotHasSayThatTheyTakeTurns() async throws {
        try script("notes", toml: "title = 'Notes'\n[actions.today]\ntitle = 'Today'\nvalue = 'day'\n[actions.week]\ntitle = 'Week'\nvalue = 'week'", "true")
        try model.files.config.change { $0.assign(Trigger(text: "option+k"), to: "notes", act: .command("week")) }
        await model.reload()
        XCTAssertTrue(model.changeSetting("key.today", of: "notes"))
        try await wait("the recording") { self.model.recording == "key" }
        try await wait("the taken keys") { !self.model.keys.taken.all.isEmpty }

        model.record(code: 40, modifiers: .option)

        XCTAssertEqual(model.keys.status, KeyStatus(words: "⌥K takes turns with Week."))
    }

    func testTheOwnKeysOfAnActionAreNoClash() async throws {
        try model.files.config.change { $0.assign(Trigger(text: "option+k"), to: "notes", act: .command("today")) }
        await model.reload()

        XCTAssertTrue(model.changeSetting("key.today", of: "notes"))

        try await wait("the keys") { self.keyField?.value == "option+k" }
        model.toggleRecording(id: "key")
        try await wait("the taken keys") { !self.model.keys.taken.all.isEmpty }
        model.record(code: 40, modifiers: .option)

        XCTAssertEqual(model.keys.status, KeyStatus(words: "⌥K is free."))
    }

    func testAnUnknownActionOpensNoPage() {
        XCTAssertFalse(model.changeSetting("key.gone", of: "notes"))
    }
}
