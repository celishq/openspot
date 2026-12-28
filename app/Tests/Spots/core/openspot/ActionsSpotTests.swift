import XCTest
@testable import OpenspotCore

final class ActionsSpotTests: BuiltInCase {
    func testEachCommandFitsTheCardsOfItsOriginAndHasNoCard() throws {
        let actions = try spot("actions")

        let offers = actions.offeredActions
        let titles = { (fits: (OfferedAction) -> Bool) in offers.filter(fits).map(\.action.title) }

        XCTAssertEqual(offers.map(\.action.title), ["Stop", "Settings", "Edit", "Share", "Add to Panel", "Remove from Panel", "Open in Float", "Put on Desktop", "Move to Front", "Move to Back", "Remove from Desktop", "Move to Trash", "Change Icon", "Draw…", "Choose File…", "Reset Icon", "Remove from Store"])
        XCTAssertEqual(offers.map(\.origins), [[], [], [.mine], [.mine, .core], [], [], [], [], [], [], [], [.mine], [], [], [], [], [.mine]])
        XCTAssertEqual(offers.map { $0.action.key?.label ?? "" }, ["", "⌘,", "⌘E", "⇧⌘C", "", "", "", "", "", "", "", "⌘⌫", "", "", "", "", ""])
        XCTAssertEqual(titles { $0.when != nil }, ["Reset Icon", "Remove from Store"])
        XCTAssertEqual(titles { $0.action.after == .close }, ["Change Icon"])
        XCTAssertEqual(titles { $0.conditions == [.offPanel] }, ["Add to Panel"])
        XCTAssertEqual(titles { $0.conditions == [.onPanel] }, ["Remove from Panel"])
        XCTAssertEqual(titles { $0.conditions == [.offDesktop] }, ["Put on Desktop"])
        XCTAssertEqual(titles { $0.conditions == [.onDesktop] }, ["Remove from Desktop"])
        XCTAssertEqual(titles { $0.conditions == [.desktopBack] }, ["Move to Front"])
        XCTAssertEqual(titles { $0.conditions == [.desktopFront] }, ["Move to Back"])
        XCTAssertEqual(titles { $0.conditions == [.running] }, ["Stop"])
        XCTAssertEqual(titles { $0.isSearchOnly }, ["Change Icon", "Draw…", "Choose File…", "Reset Icon", "Remove from Store"])
        XCTAssertEqual(titles { $0.section == .use }, ["Stop", "Open in Float"])
        XCTAssertEqual(titles { $0.conditions == [.offFloat, .overSheet] }, ["Open in Float"])
        XCTAssertEqual(titles { $0.section == .away }, ["Add to Panel", "Remove from Panel", "Put on Desktop", "Move to Front", "Move to Back", "Remove from Desktop", "Move to Trash"])
        XCTAssertEqual(offers.filter { $0.action.confirm != nil }.map(\.action.confirm), ["Removing your spot from the Store."])
        XCTAssertFalse(actions.isFound)
    }

    func testEachCommandAsksTheAPI() async throws {
        let actions = try spot("actions")

        for act in ["settings", "edit", "share", "stop", "delete"] {
            try await actions.perform(act, input: "input.openspot.item=weather\n", timeout: 60)
        }

        let opened = await app.opened
        XCTAssertEqual(opened, ["settings at spot/weather", "edit weather", "share weather", "stop weather", "delete weather"])
    }

    func testAddToPanelPutsTheSpotOnTopSelected() async throws {
        let actions = try spot("actions")
        try await actions.perform("add", input: "input.openspot.item=weather\n", timeout: 60)

        let opened = await app.opened
        XCTAssertEqual(opened, ["top weather select"])
    }

    func testRemoveFromPanelTakesTheSpotOffThePanel() async throws {
        let actions = try spot("actions")
        try await actions.perform("remove", input: "input.openspot.item=weather\n", timeout: 60)

        let opened = await app.opened
        XCTAssertEqual(opened, ["off weather"])
    }

    func testOpenInFloatAsksForTheFloat() async throws {
        let actions = try spot("actions")
        try await actions.perform("float", input: "input.openspot.item=weather\n", timeout: 60)

        let opened = await app.opened
        XCTAssertEqual(opened, ["float weather"])
    }

    func testTheDesktopActionsPutTheCardThereMoveItAndTakeItOff() async throws {
        let actions = try spot("actions")
        try script("weather", "title = 'Weather'")
        var seen: [String] = []

        for act in ["desktop", "front", "back", "leave"] {
            try await actions.perform(act, input: "input.openspot.item=weather\n", timeout: 60)
            let choice = file.read().arrangement.desktop(of: "weather")
            seen.append("\(act) \(choice.isOn == true) \(choice.isInFront)")
        }

        XCTAssertEqual(seen, ["desktop true false", "front true true", "back true false", "leave false false"])
    }

    func testChangeIconHandsEachChoiceToTheIconSpotAndResetShowsOnlyOnACardWithItsOwnIcon() async throws {
        let actions = try spot("actions")
        let icon = try spot("icon")
        let ask = { (card: String) in await actions.hook("hasIcon", card: card, origin: "mine") }
        try FileManager.default.createSymbolicLink(at: core.appendingPathComponent("openspot.spot"), withDestinationURL: repoSpots.appendingPathComponent("openspot.spot"))
        runs.api = CommandAPI(mac: Mac(), places: .test(TestEnvironment.values), app: app, runs: runs)
        runs.take(try SpotsFolder(url: root.appendingPathComponent("none"), core: repoSpots).scan())
        defer { runs.quit() }
        let acts = try XCTUnwrap(runs.byID["openspot/actions"])
        let weather = [TextBlock.Field(key: "openspot.item", value: "weather")]

        let before = await ask("weather")
        _ = try await acts.answer(to: Message("icon.draw", inputs: weather), key: "call:icon.draw")
        try await icon.perform("drawer", input: "input.openspot.value=0" + String(repeating: ".", count: 80) + "\n", timeout: 60)
        try await icon.perform("save", timeout: 60)
        let drawn = await ask("weather")
        _ = try await acts.call("icon.reset", inputs: weather)
        let after = await ask("weather")
        _ = try await acts.answer(to: Message("icon.file", inputs: weather), key: "call:icon.file")

        let opened = await app.opened
        XCTAssertEqual([before, drawn, after], [false, true, false])
        XCTAssertEqual(opened, ["open openspot/icon", "choose openspot/icon"])
    }

    func testAWhenHandlerThatReturnsAnyTextSaysYes() async throws {
        let js = try temporaryFolder().appendingPathComponent("hooks.js")
        try "export default { named({ \"openspot.item\": item }) { return item === \"a\" ? \"yes\" : \"\" } }\n".writeInline(to: js, toml: "title = 'Hooks'\n[actions.go]\ntitle = 'Go'\nwhen = 'named'\noffers = ['actions']")
        let hooks = try XCTUnwrap(try SpotFile(file: js, id: "hooks", isApp: true)?.spots.first)

        let a = await hooks.hook("named", card: "a", origin: "mine")
        let b = await hooks.hook("named", card: "b", origin: "mine")

        XCTAssertEqual([a, b], [true, false])
    }
}
