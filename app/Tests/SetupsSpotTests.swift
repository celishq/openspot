import XCTest
@testable import OpenspotCore

final class SetupsSpotTests: BuiltInCase {
    private var effects: (() -> [String])!

    override func setUp() async throws {
        try await super.setUp()
        effects = try recordEffects()
    }

    private var setups: Spot {
        get throws {
            try spot("setups")
        }
    }

    func testTheListOffersANewSetupAloneUntilThereIsOne() async throws {
        let output = try await setups.items(timeout: 60)

        XCTAssertEqual(output.items.map(\.title), ["New Setup…"])
    }

    func testTheFormMakesASetupAndTheListChecksIt() async throws {
        let form = try await setups.items(page: "new", timeout: 60)
        try await setups.perform("create", input: "input.name=Work\ninput.empty=true\n", page: "new", timeout: 60)
        let output = try await setups.items(timeout: 60)

        XCTAssertEqual(form.fields.map { $0.block.value("field") }, ["name", "empty"])
        XCTAssertEqual(output.items.map(\.title), ["Main", "Work", "New Setup…"])
        XCTAssertEqual(output.items.filter(\.isOn).map(\.run), ["Work"])
        XCTAssertEqual(output.items.map { $0.hides ?? [] }, [["get", "clean"], ["get", "clean", "delete"], ["rename", "share", "get", "clean", "delete"]])
        XCTAssertEqual(effects(), ["route back"])
    }

    func testReturnSwitchesAndNextGoesRound() async throws {
        try await setups.perform("create", input: "input.name=Work\n", page: "new", timeout: 60)

        let output = try await setups.answer("press", input: "input.openspot.item=Main\n", timeout: 60)
        XCTAssertEqual(output.items.filter(\.isOn).map(\.run), ["Main"])
        try await setups.perform("next", timeout: 60)

        XCTAssertEqual(file.read().setupName, "Work")
        XCTAssertEqual(effects(), ["route back", "notify Work"])
    }

    func testRenameAndMoveToTrash() async throws {
        try await setups.perform("create", input: "input.name=Work\n", page: "new", timeout: 60)
        try await setups.perform("rename", input: "input.openspot.item=Main\ninput.name=Home\n", timeout: 60)
        let output = try await setups.answer("delete", input: "input.openspot.item=Home\n", timeout: 60)

        XCTAssertEqual(output.items.map(\.title), ["Work", "New Setup…"])
        XCTAssertEqual(effects(), ["route back", "select Home", "notify Moved the setup Home to the Trash."])
    }

    func testARunningSpotAsksBeforeTheSwitch() async throws {
        try await setups.perform("create", input: "input.name=Work\n", page: "new", timeout: 60)
        try await setups.perform("create", input: "input.name=Off\ninput.empty=true\n", page: "new", timeout: 60)
        try file.change { $0.set(setting: "device", of: "mic", to: "1") }
        await app.run("Mic", as: "mic")

        _ = try await setups.answer("press", input: "input.openspot.item=Work\n", timeout: 60)
        XCTAssertEqual(file.read().setupName, "Off")
        XCTAssertEqual(effects().last, "route push ask:Work --title Work")
        try await setups.perform("stop", page: "ask:Work", timeout: 60)

        XCTAssertEqual(file.read().setupName, "Work")
    }

    func testATakenNameKeepsTheFormOpen() async throws {
        try await setups.perform("create", input: "input.name=Work\n", page: "new", timeout: 60)

        let output = try await setups.answer("create", input: "input.openspot.route=new\ninput.name=work\n", timeout: 60)

        XCTAssertEqual(output.fields.map { $0.block.value("field") }, ["name", "empty"])
        XCTAssertEqual(file.read().setupName, "Work")
    }

    func testAMissingSpotIsCountedAndCanLeaveTheSetup() async throws {
        try await setups.perform("create", input: "input.name=Work\n", page: "new", timeout: 60)
        try file.change { $0.arrangement.set(isOnPanel: true, of: "gone") }

        let output = try await setups.items(timeout: 60)
        XCTAssertEqual(output.items.first { $0.run == "Work" }?.subtitle, "1 spot missing")
        XCTAssertEqual(output.items.first { $0.run == "Work" }?.hides, ["delete"])
        let cleaned = try await setups.answer("clean", input: "input.openspot.item=Work\n", timeout: 60)

        XCTAssertEqual(cleaned.items.first { $0.run == "Work" }?.hides, ["get", "clean", "delete"])
        XCTAssertFalse(file.read().arrangement.names("gone"))
    }

    func testThePageOfAShareListsEachSpotWithASwitch() async throws {
        try "#!/bin/sh\n".writeScript(to: spots.appendingPathComponent("tea.spot/tea.sh"), toml: "title = 'Tea'")
        try await setups.perform("create", input: "input.name=Work\n", page: "new", timeout: 60)

        let page = try await setups.items(page: "share:Work", timeout: 60)

        XCTAssertTrue(page.fields.map { $0.block.value("field") }.contains("tea"))
    }
}
