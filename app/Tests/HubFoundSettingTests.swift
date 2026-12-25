import XCTest
@testable import OpenspotCore

@MainActor
final class HubFoundSettingTests: PanelCase {
    private func openHub() async throws {
        takeCalls()
        try script("cups", toml: "title = 'Cups'\n[actions.fill]\ntitle = 'Fill'\n[actions.pour]\ntitle = 'Pour'\n[settings]\nsize = { type = 'text', title = 'Mug size' }", "")
        try script("beta", toml: "title = 'Beta'", "")
        await model.reload()
        model.openHub()
        await model.settingsBook.read()
        model.show(tab: .settings)
    }

    private func find(_ words: String, _ item: String) {
        model.searchHub(words)
        model.pick(item)
    }

    func testAFoundSettingOfASpotShowsThePageOfThatSpotWithTheSettingMarked() async throws {
        try await openHub()

        find("mug size", "cups/size")

        XCTAssertEqual(hub.picked, "cups/size")
        XCTAssertEqual(hub.pageItem?.id, "cups")
        XCTAssertEqual(hub.pageItem?.isYours, true)
        XCTAssertEqual(hub.shownTitle, "Cups")
        XCTAssertEqual(model.settingsBook.page, .spotOf("cups"))
        XCTAssertEqual(model.settingsBook.target, "cups/size")
        XCTAssertEqual(model.selectedEntry?.id, "cups")
        try await wait("the about of the spot") { self.model.hubStore?.installedPage?.id == "cups" }
    }

    func testAFoundSettingOfOpenspotShowsTheSectionThatHoldsIt() async throws {
        try await openHub()
        let row = try XCTUnwrap(model.settingsBook.rows.rows(in: .look).first)

        find(row.title, row.item)

        XCTAssertEqual(hub.picked, row.item)
        XCTAssertEqual(hub.pageItem?.id, SpotsModel.item(of: .look))
        XCTAssertEqual(model.shownPage, .look)
        XCTAssertEqual(model.settingsBook.target, row.item)
    }

    func testTheActionsMenuOfAFoundSettingIsTheMenuOfItsSpot() async throws {
        try await openHub()
        find("mug size", "cups/size")

        model.showPageMenu(at: CGPoint(x: 10, y: 10))

        XCTAssertEqual(model.menuTarget?.entry.id, "cups")
    }

    func testAChangeOfTheSpotReachesThePageOfItsFoundSetting() async throws {
        try await openHub()
        find("mug size", "cups/size")
        XCTAssertEqual(hub.pageItem?.panelAct, .remove)

        model.takeOffPanel("cups")

        XCTAssertEqual(hub.pageItem?.panelAct, .add)
        XCTAssertEqual(hub.picked, "cups/size")
    }

    func testClearingTheSearchKeepsThePageOfAFoundSetting() async throws {
        try await openHub()
        find("mug size", "cups/size")

        model.searchHub("")
        model.takeHubItems()

        XCTAssertEqual(hub.pageItem?.id, "cups")
        XCTAssertEqual(model.settingsBook.page, .spotOf("cups"))
        XCTAssertEqual(model.settingsBook.target, "cups/size")
    }

    func testClearingTheSearchPicksTheSectionOfAFoundSettingOfOpenspot() async throws {
        try await openHub()
        let row = try XCTUnwrap(model.settingsBook.rows.rows(in: .look).first)
        find(row.title, row.item)

        model.searchHub("")

        XCTAssertEqual(hub.picked, SpotsModel.item(of: .look))
        XCTAssertEqual(model.settingsBook.page, .look)
        XCTAssertEqual(model.settingsBook.target, row.item)
    }

    func testASettingOfASpotThatTheHubLeavesOutIsNotFound() async throws {
        try "#!/bin/sh\n".writeScript(to: core.appendingPathComponent("openspot.spot/new.sh"), toml: "title = 'New spot'\nedits = 'spots'\n[settings]\nagent = { type = 'text', title = 'Agent' }")
        try await openHub()
        XCTAssertNotNil(model.settingsBook.rows.row("openspot/new/agent"))

        model.searchHub("agent")

        XCTAssertFalse(hub.items.contains { $0.id == "openspot/new/agent" })
    }

    func testBackReturnsToThePageOfAFoundSetting() async throws {
        try await openHub()
        find("mug size", "cups/size")
        model.openPage(ofSpot: "beta")

        model.goBack()

        XCTAssertEqual(hub.tab, .spots)
        XCTAssertEqual(hub.picked, "cups")
        XCTAssertEqual(model.settingsBook.page, .spotOf("cups"))
    }
}
