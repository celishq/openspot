import XCTest
@testable import OpenspotCore

@MainActor
final class AliasesSpotTests: PanelCase {
    private static let page = "openspot/aliases"

    override var folderName: String {
        "al-\(UUID().uuidString.prefix(8))"
    }

    override func setUp() async throws {
        try await super.setUp()
        try FileManager.default.createDirectory(at: core.appendingPathComponent("openspot.spot"), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: configFolder, withIntermediateDirectories: true)
        for file in ["openspot.spot/aliases.js", "openspot.spot/spot.toml"] {
            try FileManager.default.createSymbolicLink(at: core.appendingPathComponent(file), withDestinationURL: Repo.root.appendingPathComponent("core").appendingPathComponent(file))
        }
        try script("links", toml: "title = 'Links'\nplaces = ['card', 'search']\n[on]\n\"openspot.panel.open\" = true", "printf 'item=hub\\ntitle=GitHub\\n\\nitem=mail\\ntitle=Mail\\n'")
        try script("calendar", toml: "title = 'Calendar'", "printf 'item=today\\ntitle=Today\\n'")
        await model.reload()
        takeCalls()
        model.isShown = true
        model.panelWillShow()
        try await wait("the links") { self.model.runsByID["links"]?.list.all.count == 2 }
    }

    private var kept: [Alias] {
        model.files.config.read().search.aliases
    }

    private func part(_ id: String) -> SpotPart? {
        model.openParts?.parts.first { $0.id == id }
    }

    private func chooseSetAlias() throws {
        XCTAssertTrue(model.handleKey(ActionKey(name: "k", isCommand: true)))
        let row = try XCTUnwrap(model.menu?.rows.firstIndex { $0.title == "Set Alias…" }, "\(model.menu?.rows.map(\.title) ?? [])")
        model.pressMenu(row: row)
    }

    private func select(_ id: String, by query: String) async throws {
        model.query = query
        try await wait("the row \(id)") { self.model.visible.contains { $0.id == id } }
        model.selection = .card(try XCTUnwrap(model.visible.firstIndex { $0.id == id }))
    }

    private func type(_ word: String) async throws {
        try await wait("the page") { self.model.openSheetID == Self.page && self.part("word") != nil }
        model.setPart(try XCTUnwrap(part("word")), to: word)
        try await wait("the typed word") { self.part("word")?.value == word && self.model.runsByID[Self.page]?.calls.isEmpty == true }
    }

    func testSetAliasOnAFoundItemKeepsTheWordThatReturnSaves() async throws {
        try await select("links\nhub", by: "git")
        try chooseSetAlias()

        try await type("gh")
        XCTAssertEqual(part("guide.title")?.title, "GitHub")
        XCTAssertNil(part("taken"))
        XCTAssertTrue(model.handleKey(ActionKey(name: "return")))

        try await wait("the kept alias") { self.kept == [Alias(word: "gh", row: SearchRow(spot: "links", run: "hub", title: "GitHub"))] }
        try await wait("the closed page") { self.model.openSheetID == nil }
    }

    func testATakenWordSaysWhatItOpensAndSaveMovesIt() async throws {
        _ = try model.add(alias: "gh", to: "links", run: "hub")
        try await select("calendar", by: "calen")
        try chooseSetAlias()

        try await type("GH")
        try await wait("the taken word") { self.part("taken")?.title == "Opens GitHub now. Save moves it here." }
        XCTAssertTrue(model.handleKey(ActionKey(name: "return")))

        try await wait("the moved alias") { self.kept == [Alias(word: "gh", row: SearchRow(spot: "calendar", title: "Calendar"))] }
    }

    func testAnEmptyWordRemovesTheAlias() async throws {
        _ = try model.add(alias: "cal", to: "calendar", run: nil)
        try await select("calendar", by: "cal")
        try chooseSetAlias()
        try await wait("the word") { self.part("word")?.value == "cal" }

        try await type("")
        XCTAssertTrue(model.handleKey(ActionKey(name: "return")))

        try await wait("no alias") { self.kept.isEmpty }
    }

    func testTheListShowsEachAliasAndMarksOneWithNoTarget() async throws {
        _ = try model.add(alias: "gh", to: "links", run: "hub")
        _ = try model.add(alias: "cal", to: "calendar", run: nil)
        model.changeSearch(.hide(SearchRow(spot: "links", run: "hub", title: "hub")))

        model.pushFirst(Self.page, moving: false)

        try await wait("the list") { self.model.openSheet?.list.all.count == 2 }
        XCTAssertEqual(model.openSheet?.list.all.map(\.title), ["gh", "cal"])
        XCTAssertEqual(model.openSheet?.list.all.map(\.subtitle), ["GitHub · Links · Not found", "Calendar"])
    }

    func testReturnOnAnAliasChangesItsWordAndGoesBackToTheList() async throws {
        _ = try model.add(alias: "gh", to: "links", run: "hub")
        model.pushFirst(Self.page, moving: false)
        try await wait("the list") { self.model.openSheet?.list.all.count == 1 }

        model.openSheet?.list.select(run: "gh")
        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "return")))
        try await type("hub")
        XCTAssertTrue(model.handleKey(ActionKey(name: "return")))

        try await wait("the changed list") { self.model.openSheet?.list.all.map(\.title) == ["hub"] }
        XCTAssertEqual(kept, [Alias(word: "hub", row: SearchRow(spot: "links", run: "hub", title: "GitHub"))])
    }

    func testANewAliasPicksASpotThenItsWord() async throws {
        model.pushFirst(Self.page, moving: false)
        try await wait("the guide") { self.part("new") != nil }
        XCTAssertTrue(model.handleKey(ActionKey(name: "return")))
        try await wait("the spots") { self.model.openSheet?.list.all.contains { $0.run == "calendar" } == true }
        model.openSheet?.list.select(run: "calendar")
        XCTAssertTrue(model.handlePanelKey(ActionKey(name: "return")))

        try await type("cal")
        XCTAssertTrue(model.handleKey(ActionKey(name: "return")))

        try await wait("the kept alias") { self.kept == [Alias(word: "cal", row: SearchRow(spot: "calendar", title: "Calendar"))] }
        try await wait("the list with it") { self.model.openSheetID == Self.page && self.model.openSheet?.list.all.map(\.title) == ["cal"] }
    }

    func testTheSettingsRowOfASpotSetsAndRemovesItsAlias() async throws {
        let set = try XCTUnwrap(model.runs.api?.work(for: .test(["setting", "set", "--spot", "calendar", "alias", "cal"])))
        let answer = await set()
        XCTAssertEqual(answer.code, 0, answer.errors)
        XCTAssertEqual(kept.map(\.word), ["cal"])

        let list = try XCTUnwrap(model.runs.api?.work(for: .test(["setting", "list", "--spot", "calendar"])))
        let rows = await list().output
        XCTAssertTrue(rows.contains("item=calendar/alias\nspot=calendar\nname=Calendar\nkey=alias\ntitle=Alias\nvalue=cal\nkind=field"), rows)

        let remove = try XCTUnwrap(model.runs.api?.work(for: .test(["setting", "remove", "--spot", "calendar", "alias"])))
        _ = await remove()
        XCTAssertEqual(kept, [])
    }

    func testAnOpenSettingsPageShowsTheWordThatSetAliasKeeps() async throws {
        let book = model.settingsBook
        await book.read()
        XCTAssertNil(try XCTUnwrap(book.rows.aliasRow(of: "calendar")).value)
        try await select("calendar", by: "calen")
        try chooseSetAlias()

        try await type("cal")
        XCTAssertTrue(model.handleKey(ActionKey(name: "return")))

        try await wait("the word in Settings") { book.rows.aliasRow(of: "calendar")?.value == "cal" }
    }

    func testASlashAliasGivesItsTextToASheet() async throws {
        _ = try model.add(alias: "cal", to: "calendar", run: nil)

        model.query = "/cal lunch"

        XCTAssertEqual(model.visible.map(\.spot.id), ["calendar"])
        XCTAssertTrue(model.handleSearchKey(ActionKey(name: "return")))
        try await wait("the sheet") { self.model.openSheetID == "calendar" }
        try await wait("the text") { self.model.runsByID["calendar"]?.query == "lunch" }
    }
}
