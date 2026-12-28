import XCTest
@testable import OpenspotCore

@MainActor
final class TypedTextTests: PanelCase {
    private var log: URL { folder.appendingPathComponent("presses") }

    private var sent: String { (try? String(contentsOf: log, encoding: .utf8)) ?? "" }

    private func open() async throws {
        try script("links", toml: "title = 'Links'\nplaces = ['card', 'search']\n[actions.fill]\n[actions.drop]\n[actions.send]\n[on]\n\"openspot.panel.open\" = true", """
        input=$(cat)
        case "$1" in
          show) printf 'item=hub\\ntitle=GitHub: Search\\naction=fill\\nclose=done\\nplaceholder=Query\\n\\nitem=mail\\ntitle=Mail\\n\\nitem=exact\\ntitle=GitHub openspot\\n\\nitem=up\\ntitle=Follow-up\\ndetail=Hi {name}, thanks\\nplaceholder=Name\\n\\nbutton=drop\\ntitle=Drop\\nscope=item\\nclose=false\\n\\nbutton=send\\ntitle=Send\\nscope=item\\nshortcut=cmd+return\\n' ;;
          *) { echo "$1"; printf '%s\\n' "$input" | grep '^input\\.'; } >> '\(log.path)' ;;
        esac
        """)
        await model.reload()
        takeCalls()
        showPanel()
        try await wait("the links") { self.model.runsByID["links"]?.list.all.count == 4 }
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
        model.query = "github sea"
        XCTAssertEqual(model.visible.map { $0.item?.typed }, [nil])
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

    func testTextThatIsAlsoInTheItemItselfStillGoesToIt() async throws {
        try await open()

        for (query, text) in [("follow-up Anna", "Anna"), ("follow-up thanks", "thanks")] {
            model.query = query
            XCTAssertEqual(model.visible.map(\.id), ["links\nup"], query)
            XCTAssertEqual(model.visible.first?.item?.typed, text)
        }
    }

    func testAnActionOfAnItemThatClosesWhenDoneClosesThePanelAtItsEndUnlessItStays() async throws {
        try await open()
        model.query = "gh one"
        model.selection = .card(0)
        let target = try XCTUnwrap(model.target)
        let actions = try XCTUnwrap(model.entry("links")?.spot.frameActions)

        model.run(try XCTUnwrap(actions.first { $0.id == "drop" }), on: target)
        try await wait("the first action") { self.sent.contains("drop") && self.model.runsByID["links"]?.calls.isEmpty == true }
        XCTAssertEqual(host.dismissals, 0)

        model.run(try XCTUnwrap(actions.first { $0.id == "send" }), on: target)
        try await wait("the panel to close") { self.host.dismissals == 1 }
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

    private func openDone() async throws {
        let gate = folder.appendingPathComponent("gate").path
        try script("asks", toml: "title = 'Asks'\nplaces = ['card', 'search']\n[actions.push]\n[actions.slow]\n[actions.form]\nconfirm = 'Sending.'", """
        case "$1" in
          show) printf 'item=push\\ntitle=Push\\naction=push\\nclose=done\\n\\nitem=slow\\ntitle=Slow\\naction=slow\\nclose=done\\n\\nbutton=form\\ntitle=Form\\nscope=item\\nconfirm=Sending.\\n' ;;
          push) openspot route push next ;;
          slow) until [ -e '\(gate)' ]; do sleep 0.02; done ;;
          form) printf 'form=form\\n\\nfield=name\\n' ;;
        esac
        """)
        await model.reload()
        takeCalls()
        showPanel()
        model.presentSheet(of: "asks")
        try await wait("the items") { self.model.openItems?.shown.count == 2 }
    }

    private func item(_ run: String) throws -> SpotItem {
        try XCTUnwrap(model.openItems?.shown.first { $0.run == run })
    }

    func testAPressThatClosesWhenDoneStaysOnThePageItPushed() async throws {
        try await openDone()

        model.runItem(try item("push"))

        try await wait("the page") { self.model.runsByID["asks"]?.route == "next" && self.model.runsByID["asks"]?.calls.isEmpty == true }
        XCTAssertEqual(host.dismissals, 0)
        XCTAssertEqual(model.openSheetID, "asks")
    }

    func testAPressThatClosesWhenDoneLeavesAPanelThatOpenedAgainSince() async throws {
        try await openDone()
        model.runItem(try item("slow"))
        try await wait("the press") { self.model.runsByID["asks"]?.calls.isEmpty == false }
        model.panelWillHide()
        showPanel()
        let before = host.dismissals

        FileManager.default.createFile(atPath: folder.appendingPathComponent("gate").path, contents: nil)

        try await wait("the end") { self.model.runsByID["asks"]?.calls.isEmpty == true }
        XCTAssertEqual(host.dismissals, before)
    }

    func testAButtonThatWaitsToBeUndoneKeepsThePanelOfAnItemThatClosesWhenDone() async throws {
        try await openDone()
        let button = try XCTUnwrap(model.openEntry?.spot.frameActions.first { $0.id == "form" })

        model.run(button, on: SpotsModel.Target(entry: try XCTUnwrap(model.openEntry), item: try item("slow")))

        XCTAssertEqual(host.dismissals, 0)
    }
}
