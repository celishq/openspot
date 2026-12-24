import XCTest
@testable import OpenspotCore

@MainActor
final class SpotRowsTests: XCTestCase {
    private var folder: URL!

    private var file: ConfigFile {
        ConfigFile(url: folder.appendingPathComponent("config.toml"))
    }

    override func setUp() async throws {
        folder = try temporaryFolder()
    }

    private func scan() throws -> ScanResult {
        var scan = try SpotsFolder(url: folder).scan()
        scan.addSettings(in: file)
        return scan
    }

    private func spot(_ id: String) throws -> Spot {
        try XCTUnwrap(try scan().spots.first { $0.id == id })
    }

    private func rows(of id: String) throws -> [SettingRow] {
        try XCTUnwrap(try spot(id).rows).rows(in: file.read(), secrets: [:])
    }

    func testAScriptWithCommandsAndNoReadOpensToItsSettingsWhichHoldItsKeys() async throws {
        try "#!/bin/sh\n[ \"$1\" = left ] && printf 'toast=Left\\n'\n".writeScript(to: folder.spotFile("move"), toml: "title = 'Move'\n\n[actions.left]\ntitle = 'Left side'")
        let move = try spot("move")

        XCTAssertEqual(move.kind, .list)
        XCTAssertTrue(move.opensSettings)
        XCTAssertEqual(move.mainCommand, "left")
        XCTAssertEqual(try rows(of: "move").map(\.key), ["open", "key.left", "openspot.desktop", "search", "alias"])
        let press = try await SpotRuns().answer(of: move, "left", limit: 60)
        XCTAssertEqual(press, "toast=Left\n")
    }

    func testASpotHasASheetUnlessItHasCommandsAndNoEvents() throws {
        try "#!/bin/sh\n".writeScript(to: folder.spotFile("notes"), toml: "title = 'Notes'")
        try "#!/bin/sh\n".writeScript(to: folder.spotFile("move"), toml: "title = 'Move'\n\n[actions.left]\ntitle = 'Left'")
        try "#!/bin/sh\n".writeScript(to: folder.spotFile("shelf"), toml: "title = 'Shelf'\n\n[actions.left]\ntitle = 'Left'\n[actions.right]\ntitle = 'Right'\n\n\(TestSpot.sheet)")
        try "#!/bin/sh\n".writeScript(to: folder.spotFile("sum"), toml: "title = 'Sum'\n\n[on]\nsearch = true")
        let notes = try spot("notes")
        let move = try spot("move")
        let shelf = try spot("shelf")

        XCTAssertEqual([notes.hasSheet, move.hasSheet, shelf.hasSheet], [true, false, true])
        XCTAssertEqual([notes.mainAct, move.mainAct, shelf.mainAct], [.sheet, .command("left"), .sheet])
        XCTAssertEqual([notes.opensSettings, move.opensSettings, shelf.opensSettings], [false, true, false])
        XCTAssertEqual([notes.keepsHistory, move.keepsHistory, shelf.keepsHistory], [false, false, false])
        XCTAssertFalse(try XCTUnwrap(try scan().scripts.first { $0.id == "sum" }).hasSheet)
    }

    func testAnActionThatNeedsAFileHasNoKeyRowAndIsNotWhatReturnDoes() throws {
        let keep = "[actions.keep]\ntitle = 'Keep'\ntakes = ['*']\ninputs.files = { type = '[file]', required = true }"
        try "#!/bin/sh\n".writeScript(to: folder.spotFile("shelf"), toml: "title = 'Shelf'\n\n\(keep)\n\n\(TestSpot.sheet)")
        try "#!/bin/sh\n".writeScript(to: folder.spotFile("trash"), toml: "title = 'Trash'\nplaces = []\n\n\(keep)")
        try "#!/bin/sh\n".writeScript(to: folder.spotFile("tray"), toml: "title = 'Tray'\n\n\(keep)\n[actions.pour]\ntitle = 'Pour'")

        XCTAssertEqual(try ["shelf", "trash", "tray"].map { try spot($0).mainAct }, [.sheet, .settings, .command("pour")])
        XCTAssertEqual(try ["shelf", "trash", "tray"].map { try rows(of: $0).filter { $0.kind == .key }.map(\.key) }, [["open", "float"], [], ["open", "key.pour"]])
    }

    func testTheOpenKeyOfASpotShowsItsIconAndTheFloatKeyTheSymbolOfAFloat() throws {
        try "#!/bin/sh\n".writeScript(to: folder.spotFile("move"), toml: "title = 'Move'\nicon = 'arrow.left'")

        let rows = try rows(of: "move")

        XCTAssertEqual(rows.first { $0.key == "open" }?.icon, "arrow.left")
        XCTAssertEqual(rows.first { $0.key == "float" }?.icon, "rectangle.on.rectangle")
    }

    func testAValueWithANewLineStaysInItsRow() throws {
        try "#!/bin/sh\n".writeScript(to: folder.spotFile("move"), toml: "title = 'Move'\n\n[settings]\nplace = { type = 'text', title = 'Place' }")
        try file.set(setting: "place", of: "move", to: "far\n\ntext=other\nvalue=Other")

        let rows = try rows(of: "move")

        XCTAssertEqual(rows.map(\.key), ["place", "open", "float", "openspot.desktop", "search", "alias"])
        XCTAssertEqual(rows.first { $0.key == "place" }?.value, "far\n\ntext=other\nvalue=Other")
    }

    func testASpotsOwnSettingsComeBeforeItsKeysEachWithItsOwnIcon() throws {
        try "#!/bin/sh\n".writeScript(to: folder.spotFile("list"), toml: "title = 'List'\n\n[settings]\nfolder = { type = 'file', title = 'Keep in', icon = 'folder' }\ntoken = { type = 'secret', icon = 'key' }\ngroup = { type = 'choice', options = ['Type', 'Price'], default = 'Type' }")

        let rows = try rows(of: "list")

        XCTAssertEqual(rows.map(\.key), ["folder", "token", "group", "open", "float", "openspot.desktop", "search", "alias"])
        XCTAssertEqual(rows.map(\.icon).prefix(3), ["folder", "key", "slider.horizontal.3"])
    }

    func testASettingShowsItsDescriptionUnderItsTitle() throws {
        try "#!/bin/sh\n".writeScript(to: folder.spotFile("move"), toml: "title = 'Move'\n\n[settings]\nplace = { type = 'text', title = 'Place', description = 'Where the window goes.' }")

        let rows = try rows(of: "move")

        XCTAssertEqual(rows.first { $0.key == "place" }?.detail, "Where the window goes.")
    }

    func testAListSpotHasARowForEachKeyFieldKeptValueAndPlace() throws {
        let toml = """
        title = 'Shelf'
        icon = 'tray.full'
        places = ['card', 'menubar']

        [settings]
        folder = { type = 'text' }
        editor = { type = 'text', title = 'Default app', icon = 'app.badge' }

        [actions.left]
        title = 'Left side'

        [actions.right]
        title = 'Right side'

        [on]
        "openspot.sheet.open" = true
        every = 60
        """
        try "#!/bin/sh\nprintf 'item=own\\ntitle=Own\\n'\n".writeScript(to: folder.spotFile("shelf"), toml: toml)
        try file.set(setting: "folder", of: "shelf", to: "~/Code")
        try file.set(setting: "theme", of: "shelf", to: "dark")
        try file.set(setting: "theme", of: "other", to: "light")

        let rows = try rows(of: "shelf")

        XCTAssertEqual(rows.map(\.key), ["folder", "editor", "theme", "open", "key.left", "key.right", "float", "openspot.desktop", "search", "menubar", "alias"])
        XCTAssertEqual(rows.map(\.title), ["Folder", "Default app", "Theme", "Open", "Left side", "Right side", "Float at the pointer", "Show on the desktop", "Show in the search", "Show in the menu bar", "Alias"])
        XCTAssertEqual(rows.map(\.value), ["~/Code", nil, "dark", nil, nil, nil, nil, "false", "true", "false", nil])
        XCTAssertEqual(rows.map(\.icon), ["slider.horizontal.3", "app.badge", "slider.horizontal.3", "tray.full", "tray.full", "tray.full", "rectangle.on.rectangle", "menubar.dock.rectangle", "magnifyingglass", "menubar.rectangle", "character.cursor.ibeam"])
    }

    func testASourceOfAttachmentsHasAShowAsAttachmentRowThatReadsItsKey() throws {
        try "#!/bin/sh\n".writeScript(to: folder.spotFile("tab"), toml: "title = 'Browser Tab'\nuses = { attachment = '' }")
        try "#!/bin/sh\n".writeScript(to: folder.spotFile("notes"), toml: "title = 'Notes'")

        XCTAssertEqual(try rows(of: "tab").first { $0.key == "attachment" }.map { [$0.title, $0.value, $0.kind.rawValue, $0.icon] }, ["Show beside the search field", "true", "toggle", "paperclip"])
        XCTAssertNil(try rows(of: "notes").first { $0.key == "attachment" })

        try file.change { $0.arrangement.set(.attachment, isOn: false, of: "tab") }

        XCTAssertEqual(try rows(of: "tab").first { $0.key == "attachment" }?.value, "false")
    }
}
