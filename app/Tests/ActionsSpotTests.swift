import XCTest
@testable import OpenspotCore

final class ActionsSpotTests: BuiltInCase {
    func testEachCommandFitsTheCardsOfItsOriginAndHasNoCard() throws {
        let actions = try spot("actions")

        XCTAssertEqual(actions.offeredActions.map(\.action.title), ["Add to Panel", "Remove from Panel", "Share", "Settings", "Edit", "Arrange", "Change Icon", "Draw…", "Choose File…", "Reset Icon", "Stop", "Remove from Store", "Move to Trash"])
        XCTAssertEqual(actions.offeredActions.map(\.origins), [[], [], [.mine, .core], [], [.mine], [], [], [], [], [], [], [.mine], [.mine]])
        XCTAssertEqual(actions.offeredActions.map { $0.action.key?.label ?? "" }, ["", "", "⇧⌘C", "⌘,", "⌘E", "", "", "", "", "", "", "", "⌘⌫"])
        XCTAssertEqual(actions.offeredActions.map(\.when), [nil, nil, nil, nil, nil, nil, nil, nil, nil, "hasIcon", nil, "isInStore", nil])
        XCTAssertEqual(actions.offeredActions.map(\.action.after), [.stay, .stay, .stay, .stay, .stay, .stay, .close, .stay, .stay, .stay, .stay, .stay, .stay])
        XCTAssertEqual(actions.offeredActions.map(\.isOffPanelOnly), [true] + Array(repeating: false, count: 12))
        XCTAssertEqual(actions.offeredActions.map(\.isOnPanelOnly), [false, true] + Array(repeating: false, count: 11))
        XCTAssertEqual(actions.offeredActions.map(\.isRunningOnly), Array(repeating: false, count: 10) + [true, false, false])
        XCTAssertEqual(actions.offeredActions[11].action.confirm, "Removing your spot from the Store.")
        XCTAssertNil(actions.offeredActions[12].action.confirm)
        XCTAssertFalse(actions.isFound)
    }

    func testEachCommandAsksTheAPI() async throws {
        let actions = try spot("actions")

        for act in ["settings", "edit", "share", "stop", "delete", "arrange"] {
            try await actions.perform(act, input: "input.openspot.item=weather\n", timeout: 60)
        }

        let opened = await app.opened
        XCTAssertEqual(opened, ["settings at spot/weather", "edit weather", "share weather", "stop weather", "delete weather", "grid at spots"])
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
