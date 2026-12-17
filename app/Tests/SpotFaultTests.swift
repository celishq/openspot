import XCTest
@testable import OpenspotCore

@MainActor
final class SpotFaultTests: PanelCase {
    override func script(_ name: String, toml: String = "", _ body: String) throws {
        try TestSpot(toml: toml, body: "\(body)").write(to: spots.spotFile(name))
    }

    private func entry(_ id: String) -> SpotsModel.Entry? {
        model.entries.first { $0.id == id }
    }

    private func breakWeather() async throws {
        try script("weather", toml: "size = 'huge'", "echo")
        let app = core.appendingPathComponent("openspot.spot")
        try "#!/bin/sh\nprintf 'frame=\\nclass=gap-inner\\n\\ntext=why\\nvalue=%s\\n\\nbutton=copy\\ntitle=Copy\\n' \"$OPENSPOT_EDIT|$OPENSPOT_EDIT_FILE|$OPENSPOT_EDIT_FAILURE\"".writeScript(to: app.appendingPathComponent("change.sh"), toml: "title = 'Change'\nedits = 'spots'")
        try await model.reloadOnPanel()
        model.isShown = true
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

    func testTheCardOfASpotThatDoesNotLoadOpensItsEditSheetWithTheReason() async throws {
        try await breakWeather()

        model.press("weather")
        try await wait("the Edit sheet") { model.openSheetID == OwnedSheet.edit.id(of: "weather") && model.openParts != nil }

        XCTAssertEqual(model.openEntry?.spot.name, "Edit Weather")
        let why = try XCTUnwrap(model.openParts?.parts.first?.title)
        XCTAssertTrue(why.hasPrefix("weather|\(spots.spotFile("weather").path)|Weather has size = \"huge\"."), why)
    }

    func testEditAndAnOpenByItsIDOpenTheSameSheet() async throws {
        try await breakWeather()
        let sheet = OwnedSheet.edit.id(of: "weather")

        XCTAssertTrue(model.act(.edit, on: "weather"))
        try await wait("the sheet of Edit") { model.openSheetID == sheet }
        model.closeSheet(moving: false)

        XCTAssertTrue(model.open(FlowSheet(spot: "weather")))
        try await wait("the sheet of the open") { model.openSheetID == sheet }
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
