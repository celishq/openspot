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

    private func words(_ id: String, in page: Frame) -> String? {
        page.parts.first { $0.id == id }?.label
    }

    func testTheSheetIsAGuideWithNewSetupUntilThereIsOne() async throws {
        let output = try await setups.items(timeout: 60)

        XCTAssertEqual(words("guide.title", in: output), "A panel for each part of your day")
        XCTAssertEqual(words("new", in: output), "New Setup")
        XCTAssertEqual(output.items.map(\.title), [])
    }

    func testTheFormMakesASetupAndTheListChecksIt() async throws {
        let form = try await setups.items(page: "new", timeout: 60)
        try await setups.perform("create", input: "input.name=Work\ninput.start=empty\n", page: "new", timeout: 60)
        let output = try await setups.items(timeout: 60)

        XCTAssertEqual(form.fields.map { $0.block.value("field") }, ["name", "start"])
        XCTAssertEqual(output.items.map(\.title), ["Main", "Work"])
        XCTAssertEqual(output.items.filter(\.isOn).map(\.run), ["Work"])
        XCTAssertEqual(words("new", in: output), "New Setup")
        XCTAssertEqual(output.items.map { $0.hides ?? [] }, [["get", "clean"], ["get", "clean", "delete"]])
        XCTAssertEqual(effects(), ["route back", "select Work"])
    }

    func testReturnSwitchesAndNextGoesRound() async throws {
        try await setups.perform("create", input: "input.name=Work\n", page: "new", timeout: 60)

        let output = try await setups.answer("press", input: "input.openspot.item=Main\n", timeout: 60)
        XCTAssertEqual(output.items.filter(\.isOn).map(\.run), ["Main"])
        try await setups.perform("next", timeout: 60)

        XCTAssertEqual(file.read().setupName, "Work")
        XCTAssertEqual(effects(), ["route back", "select Work", "notify Work"])
    }

    func testNextOpensSetupsUntilThereAreTwo() async throws {
        try await setups.perform("next", timeout: 60)

        XCTAssertEqual(effects(), ["spot open openspot/setups"])
    }

    func testRenameIsAPushedFormThatGoesBackToTheRow() async throws {
        try await setups.perform("create", input: "input.name=Work\n", page: "new", timeout: 60)
        try await setups.perform("rename", input: "input.openspot.item=Main\n", timeout: 60)
        let form = try await setups.items(page: "rename:Main", timeout: 60)
        let taken = try await setups.answer("rename", input: "input.openspot.route=rename:Main\ninput.name=work\n", timeout: 60)
        try await setups.perform("rename", input: "input.name=Home\n", page: "rename:Main", timeout: 60)

        XCTAssertEqual(form.fields.map { $0.block.value("value") }, ["Main"])
        XCTAssertEqual(taken.root?.value("error"), "A setup named Work is already there. Pick another name.")
        XCTAssertEqual(effects().suffix(3), ["route push rename:Main --title Rename Main", "route back", "select Home"])
        let output = try await setups.items(timeout: 60)
        XCTAssertEqual(output.items.map(\.title), ["Home", "Work"])
    }

    func testReturnOpensTheSheetAndNextSetupKeepsThePanelOpen() throws {
        XCTAssertEqual(try setups.mainAct, .sheet)
        XCTAssertEqual(try setups.actions.first { $0.id == "next" }?.after, .stay)
    }

    func testMoveToTrashLeavesTheOthersInTheList() async throws {
        for name in ["Work", "Home"] { try await setups.perform("create", input: "input.name=\(name)\n", page: "new", timeout: 60) }
        let output = try await setups.answer("delete", input: "input.openspot.item=Main\n", timeout: 60)

        XCTAssertEqual(output.items.map(\.title), ["Home", "Work"])
        XCTAssertEqual(effects().last, "notify Moved the setup Main to the Trash.")
    }

    func testMoveToTrashOfTheSecondLastSetupGoesBackToTheGuide() async throws {
        try await setups.perform("create", input: "input.name=Work\n", page: "new", timeout: 60)
        let output = try await setups.answer("delete", input: "input.openspot.item=Main\n", timeout: 60)

        XCTAssertEqual(output.items.map(\.title), [])
        XCTAssertEqual(words("guide.title", in: output), "A panel for each part of your day")
        XCTAssertNil(file.read().setupName)
    }

    func testEachFormKeepsThePanelOpen() throws {
        let actions = try setups.actions.filter { ["create", "keep", "rename", "send", "stop"].contains($0.id) }

        XCTAssertEqual(actions.map(\.after), Array(repeating: .stay, count: 5))
    }

    func testARunningSpotAsksBeforeTheSwitch() async throws {
        try await setups.perform("create", input: "input.name=Work\n", page: "new", timeout: 60)
        try await setups.perform("create", input: "input.name=Off\ninput.start=empty\n", page: "new", timeout: 60)
        try file.change { $0.set(setting: "device", of: "mic", to: "1") }
        await app.run("Mic", as: "mic")

        _ = try await setups.answer("press", input: "input.openspot.item=Work\n", timeout: 60)
        XCTAssertEqual(file.read().setupName, "Off")
        let route = "ask:use:Work:Mic is running, and the switch stops it."
        XCTAssertEqual(effects().last, "route push \(route) --title Work")
        let page = try await setups.items(page: route, timeout: 60)
        XCTAssertEqual(words("running", in: page), "Mic is running, and the switch stops it.")
        try await setups.perform("stop", page: route, timeout: 60)

        XCTAssertEqual(file.read().setupName, "Work")
        XCTAssertEqual(effects().suffix(2), ["route back", "select Work"])
    }

    func testARunningSpotAsksBeforeANewEmptySetup() async throws {
        try file.change { $0.set(setting: "device", of: "mic", to: "1") }
        await app.run("Mic", as: "mic")

        _ = try await setups.answer("create", input: "input.openspot.route=new\ninput.name=Work\ninput.start=empty\n", timeout: 60)
        XCTAssertNil(file.read().setupName)
        let route = "ask:empty:Work:Mic is running, and the switch stops it."
        XCTAssertEqual(effects(), ["route push \(route) --title Work --replace"])
        try await setups.perform("stop", page: route, timeout: 60)

        XCTAssertEqual(file.read().setupName, "Work")
        XCTAssertNil(file.read().setting("device", of: "mic"))
    }

    func testATakenNameSaysSoOnTheForm() async throws {
        try await setups.perform("create", input: "input.name=Work\n", page: "new", timeout: 60)

        let output = try await setups.answer("create", input: "input.openspot.route=new\ninput.name=work\n", timeout: 60)

        XCTAssertEqual(output.root?.value("error"), "A setup named Work is already there. Pick another name.")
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
        XCTAssertEqual(words("leaves", in: page), "The file leaves out your settings, secrets and data. Check the spots you made for secrets.")
        let flipped = try await setups.answer("keep", input: "input.openspot.route=share:Work\ninput.tea=false\n", timeout: 60)
        XCTAssertEqual(flipped.fields.first { $0.block.value("field") == "tea" }?.block.value("value"), "false")
    }
}
