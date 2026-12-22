import XCTest
@testable import OpenspotCore

@MainActor
final class SearchAliasTests: PanelCase {
    private static let links = "title = 'Links'\nplaces = ['card', 'search']\n[on]\n\"openspot.panel.open\" = true"

    private var shown: [String] {
        model.visible.map(\.id)
    }

    private func open(config: String = "") async throws {
        if !config.isEmpty {
            try FileManager.default.createDirectory(at: configFolder, withIntermediateDirectories: true)
            try config.write(to: model.files.config.url, atomically: true, encoding: .utf8)
        }
        try script("links", toml: Self.links, "printf 'item=hub\\ntitle=GitHub\\n\\nitem=mail\\ntitle=Mail\\n'")
        try script("ghost", toml: "title = 'Gh'", "true")
        try script("calendar", toml: "title = 'Calendar'", "true")
        await model.reload()
        takeCalls()
        model.isShown = true
        model.panelWillShow()
        try await wait("the links") { self.model.runsByID["links"]?.list.all.count == 2 }
    }

    private func call(_ arguments: String...) async throws -> CommandAnswer {
        let work = try XCTUnwrap(model.runs.api?.work(for: .test(arguments)))
        return await work()
    }

    func testAWholeAliasPutsItsRowAboveAnExactTitleOfAnEarlierSource() async throws {
        try await open()
        model.changeSearch(.order(["openspot/spots", "links"]))

        let added = try await call("alias", "add", "GH", "links", "hub")
        model.query = "gh"

        XCTAssertEqual(added.output, "gh opens GitHub.\n", added.errors)
        XCTAssertEqual(Array(shown.prefix(2)), ["links\nhub", "ghost"])
        XCTAssertEqual(model.aliasWords["links\nhub"], "gh")
    }

    func testAPartOfAnAliasFindsItsRowBelowATitle() async throws {
        try await open()
        _ = try await call("alias", "add", "ghx", "links", "mail")

        model.query = "gh"

        XCTAssertEqual(shown.first, "ghost")
        XCTAssertTrue(shown.contains("links\nmail"))
        model.query = "ghx"
        XCTAssertEqual(shown, ["links\nmail"])
    }

    func testAWholeAliasLeadsALiveAnswer() async throws {
        try script("make", toml: "title = 'Make'\n[on]\nsearch = true", "printf 'item=ans\\ntitle=Answer\\n'")
        try await open()
        _ = try await call("alias", "add", "cal", "calendar")

        model.query = "cal"

        try await wait("the answer") { self.shown.contains("make\nans") }
        XCTAssertEqual(shown.first, "calendar")
    }

    func testAnAliasStaysInTheConfigInEachFormAPersonMayWrite() async throws {
        try await open(config: "[aliases]\nGH = { spot = \"links\", run = \"hub\" }\n\"c.l\" = { spot = \"calendar\" }\nbad = 3\n")

        XCTAssertEqual(model.config.search.aliases, [
            SearchAlias(word: "gh", row: SearchRow(spot: "links", run: "hub", title: "hub")),
            SearchAlias(word: "c.l", row: SearchRow(spot: "calendar", title: "calendar"))
        ])
        XCTAssertEqual(model.config.faults, ["config.toml: the alias bad needs a word of its own and a spot, such as gh = { spot = \"links\" }."])
        model.query = "gh"
        XCTAssertEqual(shown.first, "links\nhub")

        _ = try await call("alias", "remove", "gh")
        _ = try await call("alias", "add", "m.l", "links", "mail")

        let text = try String(contentsOf: model.files.config.url, encoding: .utf8)
        XCTAssertFalse(text.contains("GH"), text)
        XCTAssertTrue(text.contains("bad = 3"), text)
        XCTAssertTrue(text.contains("\"m.l\" = { run = \"mail\", spot = \"links\", title = \"Mail\" }"), text)
        XCTAssertEqual(Config(text: text).search.aliases.map(\.word), ["c.l", "m.l"])
    }

    func testATakenAliasMovesAndATargetKeepsOneAlias() async throws {
        try await open()
        _ = try await call("alias", "add", "gh", "links", "hub")

        let moved = try await call("alias", "add", "gh", "calendar")
        let replaced = try await call("alias", "add", "cal", "calendar")

        XCTAssertEqual(moved.output, "gh opens Calendar.\nIt opened GitHub before.\n")
        XCTAssertEqual(replaced.output, "cal opens Calendar.\nIt takes the place of gh.\n")
        XCTAssertEqual(model.files.config.read().search.aliases.map(\.word), ["cal"])
    }

    func testTheListNamesEachAliasAndSaysWhenItsTargetIsOutOfTheSearch() async throws {
        try await open()
        _ = try await call("alias", "add", "gh", "links", "hub")
        _ = try await call("alias", "add", "cal", "calendar")
        model.changeSearch(.hide(SearchRow(spot: "links", run: "hub", title: "hub")))

        let list = try await call("alias", "list")

        let lines = list.output.components(separatedBy: "\n").filter { line in ["item=", "title=", "spot=", "run=", "name=", "found="].contains { line.hasPrefix($0) } }
        XCTAssertEqual(lines, ["item=gh", "title=GitHub", "spot=links", "run=hub", "name=Links", "found=false", "item=cal", "title=Calendar", "spot=calendar", "name=Calendar", "found=true"])
        model.query = "gh"
        XCTAssertFalse(shown.contains("links\nhub"))
    }

    func testAWrongWordTargetOrAliasSaysWhatToDo() async throws {
        try await open()

        let word = try await call("alias", "add", "two words", "links")
        let spot = try await call("alias", "add", "gh", "nope")
        let item = try await call("alias", "add", "gh", "links", "gone")
        let source = try await call("alias", "add", "gh", "openspot/spots", "links")
        let alias = try await call("alias", "remove", "gh")

        XCTAssertEqual([word, spot, item, source, alias].map(\.code), [1, 1, 1, 1, 1])
        XCTAssertEqual(word.errors, "Openspot cannot use `two words`. An alias is one word that starts with a letter and holds letters, digits, `-`, `_` or `.`.\n")
        XCTAssertEqual(spot.errors, "Openspot has no spot `nope`. Run `openspot spot list` to see each one.\n")
        XCTAssertEqual(item.errors, "The search doesn't show the item `gone` of Links, so an alias cannot open it.\n")
        XCTAssertEqual(source.errors, "Openspot has no spot `openspot/spots`. Run `openspot spot list` to see each one.\n")
        XCTAssertEqual(alias.errors, "Openspot has no alias `gh`. Run `openspot alias list` to see each one.\n")
    }

    func testARowOfSettingsTakesAnAlias() async throws {
        try await open()
        let run = "openspot/undo-within"
        try await wait("the rows of Settings") { self.model.settingsBook.searchRows.all.contains { $0.run == run } }

        let added = try await call("alias", "add", "undo", "openspot/settings", run)
        model.query = "undo"

        XCTAssertEqual(added.code, 0, added.errors)
        XCTAssertEqual(shown.first, "openspot/settings\n\(run)")
        let list = try await call("alias", "list")
        XCTAssertTrue(list.output.contains("found=true"), list.output)
    }

    func testASaveOfTheSearchThatFailsIsAFailureOfItsCommand() async throws {
        try await open()
        try FileManager.default.createDirectory(at: configFolder, withIntermediateDirectories: true)
        try FileManager.default.setAttributes([.posixPermissions: 0o500], ofItemAtPath: configFolder.path)
        defer { try? FileManager.default.setAttributes([.posixPermissions: 0o700], ofItemAtPath: self.configFolder.path) }

        let hide = try await call("search", "hide", "links", "hub")
        let off = try await call("search", "off", "links")
        let add = try await call("alias", "add", "gh", "links", "hub")

        for answer in [hide, off, add] {
            XCTAssertEqual(answer.code, 1, answer.output)
            XCTAssertTrue(answer.errors.hasPrefix("Openspot could not save the search."), answer.errors)
        }
        XCTAssertEqual(model.config.search.hidden.count, 0)
    }
}
