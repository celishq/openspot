import XCTest
@testable import OpenspotCore

@MainActor
final class SpotFaultTests: PanelCase {
    override var runEnvironment: [String: String] {
        super.runEnvironment.merging(["PATH": "\(folder.appendingPathComponent("tools").path):/usr/bin:/bin"]) { _, new in new }
    }

    override func setUp() async throws {
        try await super.setUp()
        let tools = folder.appendingPathComponent("tools")
        try FileManager.default.createDirectory(at: tools, withIntermediateDirectories: true)
        for (name, body) in [("pbcopy", "cat > '\(folder.path)/clipboard'"), ("open", "echo \"$@\" > '\(folder.path)/opened'")] {
            try "#!/bin/sh\n\(body)\n".writeScript(to: tools.appendingPathComponent(name))
        }
    }

    override func script(_ name: String, toml: String = "", _ body: String) throws {
        try TestSpot(toml: toml, body: "\(body)").write(to: spots.spotFile(name))
    }

    private func entry(_ id: String) -> SpotsModel.Entry? {
        model.entries.first { $0.id == id }
    }

    private func saved(_ name: String) -> String? {
        try? String(contentsOf: folder.appendingPathComponent(name), encoding: .utf8)
    }

    private func openFault() async throws -> SheetParts {
        try script("weather", toml: "size = 'huge'", "echo")
        try await model.reloadOnPanel()
        model.isShown = true
        model.press("weather")
        try await wait("the fault sheet") { model.openParts != nil }
        return try XCTUnwrap(model.openParts)
    }

    func testAFileThatDoesNotLoadKeepsAWideCardThatSaysHowToFixIt() async throws {
        try script("weather", toml: "size = 'huge'", "echo")

        try await model.reloadOnPanel()

        let card = try XCTUnwrap(entry("weather"))
        XCTAssertEqual(card.state.title, "Fix")
        XCTAssertEqual(card.state.subtitle, "Weather")
        XCTAssertEqual(card.size, .wide)
        XCTAssertTrue(card.isOnPanel)
        XCTAssertEqual(host.notes, [])
    }

    func testAFaultCardStaysWideWhenThePersonChoseTheSmallSize() async throws {
        try script("weather", toml: "size = 'huge'", "echo")
        try await model.reloadOnPanel()

        model.prefer(.small, for: "weather")

        XCTAssertEqual(entry("weather")?.size, .wide)
    }

    func testTheFaultSheetShowsTheFileAndEachFaultWithItsFixes() async throws {
        let sheet = try await openFault()

        let text = sheet.parts.compactMap { if case .text(let value, _, _) = $0.control { value } else { nil } }.joined()
        XCTAssertTrue(text.contains(spots.spotFile("weather").path))
        XCTAssertTrue(text.contains("Weather has size = \"huge\"."))
        XCTAssertEqual(Set(sheet.parts.map(\.id)).intersection(["fix", "edit"]), ["fix", "edit"])
    }

    func testCopyPromptForAICopiesAPromptThatNamesTheFileTheFaultAndTheCheck() async throws {
        let sheet = try await openFault()
        let fix = try XCTUnwrap(sheet.parts.first { $0.id == "fix" })
        XCTAssertEqual(fix.title, "Copy prompt for AI")

        model.pressPart(fix)
        try await wait("the whole prompt") { saved("clipboard")?.hasSuffix("</request>") == true }

        let prompt = try XCTUnwrap(saved("clipboard"))
        XCTAssertTrue(prompt.contains(spots.spotFile("weather").path))
        XCTAssertTrue(prompt.contains("Weather has size = \"huge\"."))
        XCTAssertTrue(prompt.contains("check"))
    }

    func testEditOpensTheFileInTheTextEditor() async throws {
        let sheet = try await openFault()

        model.pressPart(try XCTUnwrap(sheet.parts.first { $0.id == "edit" }))
        try await wait("the editor") { saved("opened")?.hasSuffix("\n") == true }

        XCTAssertEqual(saved("opened"), "-t \(spots.spotFile("weather").path)\n")
    }

    func testAFileThatLoadsAgainTakesBackItsCard() async throws {
        try script("weather", toml: "size = 'huge'", "echo")
        try await model.reloadOnPanel()

        try script("weather", toml: "", "echo")
        await model.spotsChanged()

        XCTAssertEqual(entry("weather")?.state.title, "Weather")
        XCTAssertNil(entry("weather")?.spot.fault)
    }

    func testAFailedRunMarksItsCardUntilARunSucceeds() async throws {
        try script("ping", "echo 'Openspot cannot reach the server. Try again when the Mac is online.' >&2; exit 1")
        try await model.reloadOnPanel()

        model.tap("ping")
        try await wait("the failure") { entry("ping")?.failure != nil }
        XCTAssertEqual(entry("ping")?.failure, "Openspot cannot reach the server. Try again when the Mac is online.")
        model.closeSheet(moving: false)

        try script("ping", "exit 0")
        await model.spotsChanged()
        model.tap("ping")
        try await wait("the success") { entry("ping")?.failure == nil }
    }

    func testAChangeOfTheFolderFindsANewSpotAtOnceAndLeavesItOffThePanel() async throws {
        try await model.reloadOnPanel()

        try script("hello", "echo")
        await model.spotsChanged()

        XCTAssertFalse(model.visible.contains { $0.id == "hello" })
        model.search("hello")
        XCTAssertTrue(model.visible.contains { $0.id == "hello" })
    }

    func testAChangedScriptReadsAgainWhileTheOpenPanelShowsIt() async throws {
        try script("cups", toml: "[on]\n\"openspot.panel.open\" = true", "printf 'frame=\\ntitle=One cup\\n'")
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()
        try await wait("the first read") { entry("cups")?.state.title == "One cup" }

        try script("cups", toml: "[on]\n\"openspot.panel.open\" = true", "printf 'frame=\\ntitle=Two cups\\n'")
        await model.spotsChanged()

        try await wait("the read of the changed script") { entry("cups")?.state.title == "Two cups" }
    }

    func testAnEditThatBreaksAShownSpotMarksItsCardAndRaisesNoToast() async throws {
        try script("cups", toml: "[on]\n\"openspot.panel.open\" = true", "printf 'frame=\\ntitle=One cup\\n'")
        try await model.reloadOnPanel()
        model.isShown = true
        model.panelWillShow()
        try await wait("the first read") { entry("cups")?.state.title == "One cup" }

        try script("cups", toml: "[on]\n\"openspot.panel.open\" = true", "echo 'No cups.' >&2; exit 1")
        await model.spotsChanged()

        try await wait("the mark") { entry("cups")?.failure != nil }
        XCTAssertEqual(host.notes, [])
    }

    func testAnEditThatGivesTwoSpotsOneIDRaisesNoToast() async throws {
        try script("cups", "echo")
        try await model.reloadOnPanel()

        try script("mugs", toml: "id = 'cups'", "echo")
        await model.spotsChanged()

        XCTAssertFalse(model.lastScan.refused.isEmpty)
        XCTAssertEqual(host.notes, [])
    }
}
