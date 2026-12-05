import XCTest
@testable import OpenspotCore

@MainActor
final class CallInputTests: SpotRunsCase {
    private let marker = "MARKER-7f3c"

    private var client: String {
        Bundle(for: FakeHost.self).bundleURL.deletingLastPathComponent().appendingPathComponent("openspot").path
    }

    private func text(_ name: String) -> String {
        (try? String(contentsOfFile: path(name), encoding: .utf8)) ?? ""
    }

    @discardableResult
    private func secrets(_ values: [String: String] = [:], of spot: String = "script") throws -> SecretStore {
        let store = SecretStore(file: folder.appendingPathComponent("secrets.json"))
        for (key, value) in values { try store.keep(value, key: key, of: spot) }
        runs.secrets = store
        return store
    }

    private func everything(in folder: URL) -> String {
        let files = FileManager.default.enumerator(at: folder, includingPropertiesForKeys: nil)?.compactMap { $0 as? URL } ?? []
        return files.compactMap { try? String(contentsOf: $0, encoding: .utf8) }.joined(separator: "\n")
    }

    func testAListSettingReachesTheCallAsOneLineForEachValue() async throws {
        try script(toml: "[settings]\nfeeds = '[url]'\nfolders = '[file]'", "grep '^setting\\.' | sort > '\(path("env"))'")
        let sheet = try sheet()
        runs.take(settings: [
            KeptSetting(spot: "script", key: "feeds", value: "https://a.example\nhttps://b.example"),
            KeptSetting(spot: "script", key: "folders", value: "/tmp/a\n/tmp/b")
        ])

        sheet.show(need: .change)

        try await wait("the call") { self.text("env").hasSuffix("\n") }
        XCTAssertEqual(text("env"), "setting.feeds=https://a.example\nsetting.feeds=https://b.example\nsetting.folders=/tmp/a\nsetting.folders=/tmp/b\n")
    }

    func testACallCarriesTheValuesOfTheFieldsOfItsOwnHeaderAndOfNoOtherSpot() async throws {
        try script(toml: "[settings]\nfolder = 'text'\napi-key = 'text'", "grep '^setting\\.' | sort > '\(path("env"))'")
        try script("other", toml: "[settings]\nfolder = 'text'", log: "other", "")
        let sheet = try sheet()
        runs.take(settings: [
            KeptSetting(spot: "script", key: "folder", value: "/tmp/repos"),
            KeptSetting(spot: "script", key: "api-key", value: "k1"),
            KeptSetting(spot: "script", key: "kept", value: "not declared"),
            KeptSetting(spot: "other", key: "folder", value: "/tmp/other")
        ])

        sheet.show(need: .change)

        try await wait("the call") { self.text("env").hasSuffix("\n") }
        XCTAssertEqual(text("env"), "setting.api-key=k1\nsetting.folder=/tmp/repos\n")
    }

    func testAnActionAndAPickOfARowCarryTheKeysOfThatRowOnStdin() async throws {
        try script(toml: "", """
        case "$1" in
          show) printf 'item=a\\ntitle=A\\nmeeting=https://meet.example/a\\n\\nitem=b\\ntitle=B\\n' ;;
          *) { echo "$*"; cat; echo; } >> '\(path("input"))' ;;
        esac
        """)
        let sheet = try sheet()
        sheet.show(need: .change)
        try await wait("the rows") { sheet.list.all.count == 2 && !sheet.isShowing }
        let row = try XCTUnwrap(sheet.list.all.first)

        sheet.run(CommandAction(id: "join", title: "Join"), item: row)
        try await wait("the action") { self.text("input").contains("join\ninput.openspot.item=a") && sheet.calls.isEmpty }
        sheet.pick(row)

        try await wait("the pick") { self.text("input").contains("press\ninput.openspot.item=a") && self.text("input").hasSuffix("\n\n") }
        XCTAssertEqual(text("input"), "join\ninput.openspot.item=a\ninput.openspot.item.item=a\ninput.openspot.item.title=A\ninput.openspot.item.meeting=https://meet.example/a\n\npress\ninput.openspot.item=a\ninput.openspot.item.item=a\ninput.openspot.item.title=A\ninput.openspot.item.meeting=https://meet.example/a\n\n")
    }

    func testASpotReadsItsSecretWithSettingGetAndTheHostRecordsItNowhere() async throws {
        let logs = folder.appendingPathComponent("logs")
        let stats = folder.appendingPathComponent("stats")
        runs = SpotRuns(environment: ProcessInfo.processInfo.environment, clock: clock.value, stopPause: 0.2, log: CallLog(folder: logs), stats: stats)
        takeCalls()
        var told: [String] = []
        runs.onReport = { _, report in
            switch report {
            case .toast(let note): told.append(note.words)
            default: break
            }
        }
        try script(toml: "[settings]\ntoken = 'secret'", """
        env > '\(path("env"))'
        echo "$*" > '\(path("arguments"))'
        cat > '\(path("stdin"))'
        token=$('\(client)' setting get token)
        printf '%s' "$token" > '\(path("seen"))'
        \(TestSpot.notify) "Got $token"
        printf 'text=a\\ntitle=%s\\n---\\n' "$token"
        echo "Cannot reach the server with $token" >&2
        exit 1
        """)
        let sheet = try sheet()
        try secrets(["token": marker])

        sheet.pressCard()

        try await wait("the toast and the failure") { told.contains("Got •••") && told.contains("Cannot reach the server with •••") }
        try await allEnded()
        runs.quit()
        _ = CallLog(folder: logs).text(of: "script")
        XCTAssertEqual(text("seen"), marker)
        XCTAssertFalse(text("env").contains(marker))
        XCTAssertFalse(text("arguments").contains(marker))
        XCTAssertFalse(text("stdin").contains(marker))
        XCTAssertFalse(told.joined().contains(marker))
        XCTAssertEqual(sheet.failure, "Cannot reach the server with •••")
        XCTAssertTrue(everything(in: logs).contains("Cannot reach the server with •••"))
        XCTAssertFalse(everything(in: logs).contains(marker))
        XCTAssertFalse(everything(in: stats).isEmpty)
        XCTAssertFalse(everything(in: stats).contains(marker))
    }

    func testAnActionThatFailsHidesTheSecretInItsFailure() async throws {
        runs.onReport = { _, _ in }
        takeCalls()
        try script(toml: "[settings]\ntoken = 'secret'", """
        token=$('\(client)' setting get token)
        case "$1" in
          login) echo "Cannot reach the server with $token" >&2; exit 1 ;;
        esac
        """)
        let sheet = try sheet()
        try secrets(["token": marker])
        var failures: [String] = []
        sheet.onReport = { if case .toast(let note) = $0, note.kind == .failure, note.fix == nil { failures.append(note.words) } }

        sheet.run(CommandAction(id: "login", title: "Log in", scope: .spot), item: nil)

        try await wait("the failure") { !failures.isEmpty }
        XCTAssertEqual(failures, ["Cannot reach the server with •••"])
    }

    func testAPlainFieldNeverGetsTheSecretThatAnOlderHeaderKeptUnderItsKey() async throws {
        try script(toml: "[settings]\ntoken = 'text'", "env > '\(path("env"))'\ncat > '\(path("input"))'")
        let sheet = try sheet()
        try secrets(["token": marker])

        sheet.show(need: .change)

        try await wait("the call") { self.text("env").contains("OPENSPOT_ID") && !sheet.isShowing }
        XCTAssertFalse(text("env").contains(marker))
        XCTAssertFalse(text("input").contains(marker))
    }

    private func settingRows(fields: [Manifest.Setting], config: String = "") throws -> String {
        let file = ConfigFile(url: folder.appendingPathComponent("config.toml"))
        try config.write(to: file.url, atomically: true, encoding: .utf8)
        let settings = SpotRows(spot: "script", fields: fields, tiles: [], keys: [], defaults: SpotChoices(), name: "")
        return try PrintForm.frame.text(of: settings.rows(in: file.read(), secrets: try secrets(["token": marker]).read()["script"] ?? [:]))
    }

    private func field(_ key: String, secret: Bool) throws -> Manifest.Setting {
        try XCTUnwrap(Manifest(text: "[settings]\n\(key) = '\(secret ? "secret" : "text")'", folder: "/spots").settings.first)
    }

    func testTheRowsOfSettingsShowThatASecretIsSetAndNotItsValue() throws {
        let rows = try settingRows(fields: [field("token", secret: true)])

        XCTAssertFalse(rows.contains(marker))
        XCTAssertTrue(rows.contains("value=set"))
    }

    func testASecretShowsNeitherInAPlainFieldOfItsKeyNorAsAKeptValue() throws {
        let plain = try settingRows(fields: [field("token", secret: false)])
        let dropped = try settingRows(fields: [], config: "[[settings]]\nspot = \"script\"\nkey = \"city\"\nvalue = \"Paris\"\n")

        XCTAssertFalse(plain.contains(marker))
        XCTAssertFalse(plain.contains("value="))
        XCTAssertFalse(dropped.contains(marker))
        XCTAssertFalse(dropped.contains("token"))
        XCTAssertTrue(dropped.contains("value=Paris"))
    }
}
