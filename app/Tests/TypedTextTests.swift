import XCTest
@testable import OpenspotCore

@MainActor
final class TypedTextTests: PanelCase {
    private var log: URL { folder.appendingPathComponent("presses") }

    private var sent: String { (try? String(contentsOf: log, encoding: .utf8)) ?? "" }

    private func open() async throws {
        try script("links", toml: "title = 'Links'\nplaces = ['card', 'search']\n[actions.fill]\n[on]\n\"openspot.panel.open\" = true", """
        input=$(cat)
        case "$1" in
          show) printf 'item=hub\\ntitle=GitHub: Search\\naction=fill\\nclose=false\\nplaceholder=Query\\n\\nitem=mail\\ntitle=Mail\\n\\nitem=exact\\ntitle=GitHub openspot\\n' ;;
          *) { echo "$1"; printf '%s\\n' "$input" | grep '^input\\.'; } >> '\(log.path)' ;;
        esac
        """)
        await model.reload()
        takeCalls()
        showPanel()
        try await wait("the links") { self.model.runsByID["links"]?.list.all.count == 3 }
        try model.add(alias: "gh", to: "links", run: "hub")
        try model.add(alias: "m", to: "links", run: "mail")
    }

    func testAnAliasWithTextAfterItLeadsAndHandsTheTextToItsItem() async throws {
        try await open()

        model.query = "gh open spot"

        XCTAssertEqual(model.visible.first?.id, "links\nhub")
        XCTAssertEqual(model.visible.first?.state.subtitle, "With \"open spot\"")
        model.selection = .card(0)
        model.runSelected()
        try await wait("the press") { self.sent.contains("openspot.text") }
        XCTAssertEqual(sent, "fill\ninput.openspot.item=hub\ninput.openspot.text=open spot\n")
        try await wait("the panel to close") { self.host.dismissals == 1 }
    }

    func testANameWithTextAfterItShowsBelowAnItemThatMatchesTheWholeText() async throws {
        try await open()

        model.query = "github openspot"

        XCTAssertEqual(model.visible.map(\.id), ["links\nexact", "links\nhub"])
        XCTAssertEqual(model.visible.last?.item?.typed, "openspot")
        model.query = "GitHub search one two"
        XCTAssertEqual(model.visible.map { $0.item?.typed }, ["one two"])
    }

    func testANameWithTextAfterItShowsAboveTheAnswersThatStandInForAMiss() async throws {
        try script("store", toml: "title = 'Store'\n[on]\nsearch = true", "printf 'item=look\\ntitle=Look in the Store\\n'")
        try await open()
        model.changeSearch(.order(["links", SpotsModel.otherSources, "store"]))

        model.query = "github one"

        try await wait("the answer") { self.model.visible.contains { $0.id == "store\nlook" } }
        XCTAssertEqual(model.visible.map(\.id), ["links\nhub", "store\nlook"])
    }

    func testAnItemThatTakesNoTextIsNotFoundByTextAfterItsNameOrAlias() async throws {
        try await open()

        for query in ["mail ann", "m ann"] {
            model.query = query
            XCTAssertFalse(model.visible.contains { $0.id == "links\nmail" }, query)
        }
    }

    func testAnAliasAloneHandsNoText() async throws {
        try await open()

        model.query = "gh "

        XCTAssertEqual(model.visible.first?.id, "links\nhub")
        XCTAssertNil(model.visible.first?.item?.typed)
    }

    func testAHiddenItemStaysHiddenWhenTextFollowsItsName() async throws {
        try await open()
        model.changeSearch(.hide(SearchRow(spot: "links", run: "hub", title: "hub")))

        for query in ["gh one", "github one"] {
            model.query = query
            XCTAssertFalse(model.visible.contains { $0.id == "links\nhub" }, query)
        }
    }
}
