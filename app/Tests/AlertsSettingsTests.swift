import XCTest
@testable import OpenspotCore

final class AlertsSettingsTests: PanelCase {
    private let api = "https://\(UUID().uuidString.lowercased()).example.com"
    private let board = FakeClipboard()

    override var defaultConfig: URL? {
        Repo.root.appendingPathComponent("app/defaults.toml")
    }

    override func setUpFolder() throws {
        try FileManager.default.createDirectory(at: core, withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: Repo.root.appendingPathComponent("core/alerts.spot"), to: core.appendingPathComponent("alerts.spot"))
    }

    override func setUp() async throws {
        try await super.setUp()
        try model.files.account.keep(try DemoAccount.alice.key())
        model.runs.fetch = Fetch(configuration: FakeWeb.configuration, wait: 30, api: api)
        let data = configFolder.appendingPathComponent("data/alerts", isDirectory: true)
        try FileManager.default.createDirectory(at: data, withIntermediateDirectories: true)
        try Data("[{\"id\":\"c1\",\"name\":\"CI\",\"notify\":true},{\"id\":\"c2\",\"name\":\"Home server\",\"notify\":false}]".utf8).write(to: file)
        let used = Date().addingTimeInterval(-7200).formatted(.iso8601)
        serve("/alerts/channels/c1", body: "frame=\nname=CI\nused=\(used)\n")
        serve("/alerts/channels/c2", body: "frame=\nname=Home server\n")
        takeCalls(mac: Mac(clipboard: board))
        await model.reload()
        model.openSettings(at: .page(.spotOf("alerts")))
        try await wait("the channels") { self.titles("channels") == ["CI", "Home server"] }
    }

    private var file: URL {
        configFolder.appendingPathComponent("data/alerts/channels.json")
    }

    func testTheAddPlaceOpensSettingsOnTheNameOfANewChannel() async throws {
        model.closeHub()
        model.settingsBook.settingItems = [:]

        model.openSettings(at: try XCTUnwrap(SettingsPlace(place: "add/alerts/channels")))

        try await wait("the name form") { self.model.settingsForm != nil }
        XCTAssertEqual(model.settingsForm?.draft.form.fields.map(\.name), ["name"])
        XCTAssertEqual(model.settingsForm?.entry.id, "alerts")
    }

    private func names() throws -> [String] {
        let list = try JSONSerialization.jsonObject(with: Data(contentsOf: file)) as? [[String: Any]]
        return list?.compactMap { $0["name"] as? String } ?? []
    }

    private var book: SettingsBook {
        model.settingsBook
    }

    private func serve(_ path: String, _ status: Int = 200, body: String = "") {
        FakeWeb.answers.withLock { $0[api + path] = .init(status: status, body: Data(body.utf8), headers: [:]) }
    }

    private func asked(_ path: String) -> [URLRequest] {
        FakeWeb.asked.withLock { $0.filter { $0.url?.absoluteString == api + path } }
    }

    private func body(of request: URLRequest) -> String {
        guard let stream = request.httpBodyStream else { return String(decoding: request.httpBody ?? Data(), as: UTF8.self) }
        stream.open()
        defer { stream.close() }
        var bytes = Data()
        var chunk = [UInt8](repeating: 0, count: 4096)
        while case let count = stream.read(&chunk, maxLength: chunk.count), count > 0 { bytes.append(contentsOf: chunk.prefix(count)) }
        return String(decoding: bytes, as: UTF8.self)
    }

    private func titles(_ setting: String) -> [String] {
        book.settingItems["alerts/\(setting)"]?.items.map(\.title) ?? []
    }

    private func item(_ title: String) throws -> SpotItem {
        try XCTUnwrap(book.settingItems["alerts/channels"]?.items.first { $0.title == title })
    }

    private func row(_ setting: String) throws -> SettingRow {
        try XCTUnwrap(book.rows.row("alerts/\(setting)"))
    }

    func testSettingsListTheChannelsOfThisMacEachWithItsNotifySwitchAndSayHowThisMacReads() async throws {
        try await wait("this Mac") { self.titles("delivery") == ["This Mac"] }
        let read = try XCTUnwrap(asked("/alerts/channels/c1").first)
        XCTAssertTrue(read.value(forHTTPHeaderField: "Authorization")?.hasPrefix("Nostr ") == true)

        XCTAssertEqual(try item("CI").isOn, true)
        XCTAssertEqual(try item("Home server").isOn, false)
        XCTAssertEqual(try item("CI").subtitle, "Sent 2 h ago")
        XCTAssertEqual(try item("Home server").subtitle, "Never sent")
        XCTAssertEqual(try row("channels").detail?.isEmpty, false)
        XCTAssertEqual(book.settingItems["alerts/delivery"]?.items.first?.subtitle, "When you open the panel")
        XCTAssertNil(book.settingItems["alerts/delivery"]?.remove)
        XCTAssertEqual(book.settingItems["alerts/channels"]?.remove?.id, "channel-remove")
        XCTAssertEqual(book.settingItems["alerts/channels"]?.new?.title, "Add a Channel…")
    }

    func testOpenItListsNoActionOfTheChannelList() async throws {
        try await wait("the rows") { self.book.rows.row("alerts/channels") != nil }

        XCTAssertEqual(book.rows.openRows(of: "alerts", hasPanel: true).filter { $0.place == nil }.map(\.title), [])
        XCTAssertEqual(model.runsByID["alerts"]?.spot.commands.map(\.id), [])
    }

    func testAddAsksForANameThenShowsTheTokenOnceAndCopiesACommandThatSendsAnAlert() async throws {
        serve("/alerts/channels", body: "id=c3\ntoken=abc.def\n")
        serve("/alerts/channels/c3", body: "frame=\nname=Deploys\n")
        try await wait("the rows") { self.book.rows.row("alerts/channels") != nil }

        model.addItem(to: try row("channels"))
        try await wait("the name form") { self.model.settingsForm?.draft.form.fields.map(\.name) == ["name"] }
        XCTAssertEqual(model.settingsForm?.draft.form.save, "Add")
        model.setSettingsFormValue("Deploys", for: "name")
        model.submitSettingsForm()

        try await wait("the token") { self.model.settingsForm?.draft.form.save == "Copy Command" }
        let draft = try XCTUnwrap(model.settingsForm?.draft)
        XCTAssertEqual(draft.form.title, "Deploys can take alerts")
        XCTAssertEqual(draft.form.fields.map(\.label), ["Copy it now: it shows only once."])
        XCTAssertEqual(draft.form.fields.map(\.name), ["command"])
        XCTAssertTrue(draft.form.isReadOnly)
        XCTAssertEqual(draft.escapeWords, "Done")
        XCTAssertTrue(draft.values["command"]?.hasSuffix("/alerts/abc.def") == true)
        model.submitSettingsForm()

        try await wait("the copy") { self.board.text().hasPrefix("curl ") }
        XCTAssertTrue(board.text().hasSuffix(" \(api)/alerts/abc.def"), board.text())
        try await wait("the form closes") { self.model.settingsForm == nil }
        XCTAssertEqual(try names(), ["CI", "Home server", "Deploys"])
        try await wait("the new row") { self.titles("channels") == ["CI", "Home server", "Deploys"] }
    }

    func testRemoveRemovesTheChannelAfterItsToast() async throws {
        serve("/alerts/channels/c2")
        try await wait("the rows") { self.book.rows.row("alerts/channels") != nil }

        model.remove(try item("Home server"), from: try row("channels"))
        let toast = try XCTUnwrap(model.toasts.queue.first { $0.note.fix == .wait })
        XCTAssertEqual(toast.note.words, "Removing the channel.")
        XCTAssertTrue(asked("/alerts/channels/c2").allSatisfy { $0.httpMethod == "GET" })
        model.toasts.dismiss(toast.id)

        try await wait("the delete") { self.asked("/alerts/channels/c2").contains { $0.httpMethod == "DELETE" } }
        try await wait("the list") { (try? self.names()) == ["CI"] }
        try await wait("the rows without it") { self.titles("channels") == ["CI"] }
    }

    func testTheSwitchOfAChannelTurnsItsNotifyOnThisMac() async throws {
        serve("/alerts/channels/c2")
        try await wait("the rows") { self.book.rows.row("alerts/channels") != nil }

        model.flip(try item("Home server"), of: try row("channels"))

        try await wait("the switch") { (try? self.item("Home server").isOn) == true }
        XCTAssertTrue(asked("/alerts/channels/c2").allSatisfy { $0.httpMethod == "GET" })
    }

    func testAChannelThatTheServerDoesNotHaveSaysSoAndStaysInTheList() async throws {
        serve("/alerts/channels/c2", 404, body: "{\"error\":\"The channel is gone.\"}")

        model.closeHub()
        model.openSettings(at: .page(.spotOf("alerts")))

        try await wait("the words") { (try? self.item("Home server").subtitle) == "Not on the server" }
        XCTAssertEqual(try names(), ["CI", "Home server"])
    }
}
