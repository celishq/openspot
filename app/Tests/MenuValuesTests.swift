import XCTest
@testable import OpenspotCore

@MainActor
final class MenuValuesTests: XCTestCase {
    private struct Cases: Decodable {
        struct Action: Decodable {
            let title: String
            let code: String
            let pattern: String?
            let isRequired: Bool?
        }

        struct Menu: Decodable {
            let typed: String
            let shows: [String]
        }

        struct Number: Decodable {
            let of: String
            let typed: String
            let shows: [String]
            let says: String?
        }

        let actions: [Action]
        let rare: [String]
        let menus: [Menu]
        let numbers: [Number]
    }

    private func cases() throws -> Cases {
        try JSONDecoder().decode(Cases.self, from: Data(contentsOf: Repo.root.appendingPathComponent("app/Tests/Vectors/menus.json")))
    }

    private func spot(_ toml: String, _ actions: [CommandAction]) -> Spot {
        let manifest = Manifest(text: toml, folder: "ads.spot")
        XCTAssertNil(manifest.fault)
        var spot = Spot(id: "ads", name: "Ads", url: URL(fileURLWithPath: "/bin/true"), kind: .list, frameActions: actions)
        spot.actions = manifest.actions
        return spot
    }

    private func menu(of cases: Cases) throws -> ActionMenu {
        let declared = cases.actions.enumerated().map { index, action in
            let input = action.pattern.map { "\ninputs.value = { type = 'number'\($0.isEmpty ? "" : ", pattern = '\($0)'")\(action.isRequired == true ? ", required = true" : "") }" } ?? ""
            return "[actions.a\(index)]\ntitle = '\(action.title)'\ncode = '\(action.code)'\(input)\n"
        }
        let actions = cases.actions.enumerated().map { CommandAction(id: "a\($0.offset)", title: $0.element.title) }
        return try XCTUnwrap(ActionMenu(spot: spot(declared.joined(separator: "\n"), actions), items: [SpotItem(title: "One", run: "1")], showsOpen: false, searchOnly: cases.rare.map { CommandAction(id: $0, title: $0) }))
    }

    private func shown(_ menu: ActionMenu, for typed: String) -> [String] {
        var menu = menu
        menu.search(typed)
        return menu.shown.map { $0.mark.isEmpty ? $0.title : "\($0.title) (\($0.mark))" }
    }

    func testTheMenuShowsWhatTheBrowserShowsForEachText() throws {
        let cases = try cases()
        let menu = try menu(of: cases)

        XCTAssertEqual(cases.menus.map { shown(menu, for: $0.typed) }, cases.menus.map(\.shows))
    }

    private func asking(_ title: String, in menu: ActionMenu) -> ActionMenu {
        var menu = menu
        while menu.selectedRow?.title != title { menu.move(by: 1) }
        XCTAssertTrue(menu.asksForNumber())
        return menu
    }

    func testAnActionThatNeedsOnlyANumberAsksForItInTheMenu() throws {
        let cases = try cases()
        for number in cases.numbers {
            let menu = try asking(number.of, in: menu(of: cases))
            var typed = menu
            typed.search(number.typed)

            XCTAssertEqual(shown(menu, for: number.typed), number.shows)
            XCTAssertEqual(typed.lines.last, number.says.map(MenuLine.miss) ?? .row(0))
            XCTAssertEqual(menu.prompt, number.of.replacingOccurrences(of: "…", with: ""))
        }
    }

    func testLeavingTheNumberShowsTheActionsAgain() throws {
        let menu = try menu(of: cases())
        var asking = asking("Target ROAS…", in: menu)
        asking.search("0.2")
        asking.leaveNumber()

        XCTAssertEqual(asking.shown, menu.rows)
        XCTAssertEqual(asking.prompt, "Search actions")
        XCTAssertEqual(asking.query, "")
    }

    func testAMenuMadeAgainKeepsTheNumberOnlyOfAnActionThatItStillHas() throws {
        let menu = try menu(of: cases())
        var asking = asking("Target ROAS…", in: menu)
        asking.search("0.2")
        var same = menu
        same.takeField(of: asking)
        var gone = try XCTUnwrap(ActionMenu(spot: spot("[actions.stop]\ntitle = 'Stop'\n", [CommandAction(id: "stop", title: "Stop")]), items: [SpotItem(title: "One", run: "1")], showsOpen: false))
        gone.takeField(of: asking)

        XCTAssertEqual(same.shown.map(\.title), ["Target ROAS 0.2"])
        XCTAssertFalse(gone.takesNumber)
        XCTAssertEqual(gone.query, "")
        XCTAssertEqual(gone.shown.map(\.title), ["Stop"])
    }

    func testAnActionWithMoreThanANumberOpensItsForm() throws {
        let spot = spot("[actions.refund]\ntitle = 'Refund…'\ninputs.amount = { type = 'number' }\ninputs.reason = 'text'\n", [CommandAction(id: "refund", title: "Refund…")])
        var menu = try XCTUnwrap(ActionMenu(spot: spot, items: [SpotItem(title: "One", run: "1")], showsOpen: false))

        XCTAssertFalse(menu.asksForNumber())
    }

    func testTheRowOfACodeStandsBeforeTheOthersThatItNames() throws {
        XCTAssertEqual(try shown(menu(of: cases()), for: "b").first, "Campaign Budget… (B)")
    }

    func testATypedNumberGoesWithTheAction() throws {
        var menu = try menu(of: cases())
        menu.search("BC=75")

        let action = try XCTUnwrap(menu.press()?.action)

        XCTAssertEqual(action.callName, "a0")
        XCTAssertEqual(action.carried, [.init(key: "value", value: "75")])
    }

    func testAMenuWithANumberToTypeHasASearch() throws {
        let spot = spot("[actions.cap]\ntitle = 'Cap…'\ninputs.value = { type = 'number' }\n", [CommandAction(id: "cap", title: "Cap…")])

        XCTAssertTrue(try XCTUnwrap(ActionMenu(spot: spot, items: [SpotItem(title: "One", run: "1")], showsOpen: false)).isSearchable)
    }
}
