import XCTest
@testable import OpenspotCore

@MainActor
final class MenuValuesTests: XCTestCase {
    private struct Cases: Decodable {
        struct Action: Decodable {
            let title: String
            let code: String
            let pattern: String?
        }

        struct Menu: Decodable {
            let typed: String
            let shows: [String]
        }

        let actions: [Action]
        let rare: [String]
        let menus: [Menu]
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
            let input = action.pattern.map { "\ninputs.value = { type = 'number'\($0.isEmpty ? "" : ", pattern = '\($0)'") }" } ?? ""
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
