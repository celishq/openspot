import XCTest
@testable import OpenspotCore

final class AlertsSettingsTests: PanelCase {
    private let api = "https://\(UUID().uuidString.lowercased()).example.com"
    private let board = FakeClipboard()

    override var defaultConfig: URL? {
        Repo.root.appendingPathComponent("app/defaults.toml")
    }

    override func places() -> AppPlaces {
        let servers = OpenspotServers(store: OpenspotServers.local.store, registry: OpenspotServers.local.registry, api: api)
        return AppPlaces(environment: environment, home: folder, defaults: defaults, trash: trash, defaultConfig: defaultConfig, disk: configDisk, fetch: Fetch(configuration: FakeWeb.configuration, wait: 30, servers: servers), network: storeNetwork)
    }

    override func setUpFolder() throws {
        try FileManager.default.createDirectory(at: core, withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: Repo.root.appendingPathComponent("core/alerts.spot"), to: core.appendingPathComponent("alerts.spot"))
    }

    override func setUp() async throws {
        try await super.setUp()
        try model.files.account.keep(try DemoAccount.alice.key())
        serve("/alerts", body: "")
        let used = Date().addingTimeInterval(-7200).formatted(.iso8601)
        serve("/alerts/senders", body: "item=CI\nmade=2026-12-20T10:00:00Z\nused=\(used)\nnotify=true\n\nitem=Home server\nmade=2026-12-19T10:00:00Z\nnotify=false\n")
        takeCalls(mac: Mac(clipboard: board))
        await model.reload()
        model.openSettings(at: .page(.spotOf("alerts")))
        try await wait("the senders") { self.titles("senders") == ["CI", "Home server"] }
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
        book.given["alerts/\(setting)"]?.items.map(\.title) ?? []
    }

    private func item(_ title: String) throws -> SpotItem {
        try XCTUnwrap(book.given["alerts/senders"]?.items.first { $0.title == title })
    }

    private func row(_ setting: String) throws -> SettingRow {
        try XCTUnwrap(book.rows.row("alerts/\(setting)"))
    }

    func testSettingsListTheSendersOfTheServerEachWithItsNotifySwitchAndSayHowThisMacReads() async throws {
        try await wait("this Mac") { self.titles("delivery") == ["This Mac"] }

        XCTAssertEqual(try item("CI").isOn, true)
        XCTAssertEqual(try item("Home server").isOn, false)
        XCTAssertEqual(try item("CI").subtitle, "Sent 2h ago")
        XCTAssertEqual(try item("Home server").subtitle, "Never sent")
        XCTAssertEqual(try row("senders").detail?.isEmpty, false)
        XCTAssertEqual(book.given["alerts/delivery"]?.items.first?.subtitle, "Every minute")
        XCTAssertNil(book.given["alerts/delivery"]?.remove)
        XCTAssertEqual(book.given["alerts/senders"]?.remove?.id, "revoke")
        XCTAssertNotNil(book.given["alerts/senders"]?.new)
    }

    func testAddAsksForANameThenShowsTheTokenOnceAndCopiesACommandThatSendsAnAlert() async throws {
        serve("/alerts/senders", body: "token=abc.def\n")
        try await wait("the rows") { self.book.rows.row("alerts/senders") != nil }

        model.addItem(to: try row("senders"))
        try await wait("the name form") { self.model.settingsForm?.draft.form.fields.map(\.name) == ["name"] }
        XCTAssertEqual(model.settingsForm?.draft.form.save, "Add")
        model.setSettingsFormValue("Deploys", for: "name")
        model.submitSettingsForm()

        try await wait("the token") { self.model.settingsForm?.draft.form.save == "Copy Command" }
        let draft = try XCTUnwrap(model.settingsForm?.draft)
        XCTAssertEqual(draft.form.fields.map(\.name), ["command"])
        XCTAssertTrue(draft.form.isReadOnly)
        XCTAssertEqual(draft.escapeWords, "Done")
        XCTAssertTrue(draft.values["command"]?.hasSuffix("/alerts/abc.def") == true)
        model.submitSettingsForm()

        try await wait("the copy") { self.board.text().hasPrefix("curl ") }
        XCTAssertTrue(board.text().hasSuffix(" \(api)/alerts/abc.def"), board.text())
        try await wait("the form closes") { self.model.settingsForm == nil }
    }

    func testRemoveRevokesTheSenderAfterItsToast() async throws {
        serve("/alerts/senders/Home%20server")
        try await wait("the rows") { self.book.rows.row("alerts/senders") != nil }

        model.remove(try item("Home server"), from: try row("senders"))
        let toast = try XCTUnwrap(model.toasts.queue.first { $0.note.fix == .wait })
        XCTAssertTrue(asked("/alerts/senders/Home%20server").isEmpty)
        model.toasts.dismiss(toast.id)

        try await wait("the delete") { self.asked("/alerts/senders/Home%20server").first?.httpMethod == "DELETE" }
    }

    func testTheSwitchOfASenderTurnsItsNotify() async throws {
        serve("/alerts/senders/Home%20server")
        try await wait("the rows") { self.book.rows.row("alerts/senders") != nil }

        model.flip(try item("Home server"), of: try row("senders"))

        try await wait("the switch") { self.asked("/alerts/senders/Home%20server").first?.httpMethod == "POST" }
        XCTAssertEqual(body(of: try XCTUnwrap(asked("/alerts/senders/Home%20server").first)), "notify=true\n")
    }
}
