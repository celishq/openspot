import XCTest
@testable import OpenspotCore

@MainActor
final class PagePreviewTests: PanelCase {
    private var configText: String {
        (try? String(contentsOf: folder.appendingPathComponent("config/config.toml"), encoding: .utf8)) ?? ""
    }

    private func arrange() async throws {
        let actions = [("cut", "Cut"), ("trim", "Trim"), ("play", "Play")].map { "[actions.\($0.0)]\ntitle = '\($0.1)'\noffers = ['attachments']\ninputs.file = { type = 'file', required = true }" }
        try script("clips", toml: "title = 'Clips'\n" + actions.joined(separator: "\n"), "")
        try script("keep", toml: "title = 'Keep'\n[actions.keep]\ntitle = 'Keep'\noffers = ['attachments']\ninputs.url = { type = 'url', required = true }", "")
        await model.reload()
        model.arrange()
    }

    private func show(_ section: SettingsPage.Section) {
        model.show(tab: .settings)
        model.pick("openspot:\(section.rawValue)")
    }

    private func look(_ name: String, corner: Double? = nil) -> ListedTheme {
        var choices = ThemeValues()
        choices[ThemeKey(section: "look", key: "glass")] = .string("clear")
        if let corner { choices[ThemeKey(section: "look", key: "corner")] = .number(corner) }
        return ListedTheme(name: name, isBuiltIn: true, isUsed: false, colours: Theme.Colours(choices: choices, exact: ThemeValues()), layout: Theme.Layout(choices: choices, exact: ThemeValues()))
    }

    func testTheContextMenuPageShowsADemoCardWithTheMenuInItsOrderAndLeavingItPutsThePanelBack() async throws {
        try await arrange()
        let placements = model.placements
        let config = configText

        show(.contextMenu)

        XCTAssertEqual(model.menuDemo?.type, .file)
        XCTAssertEqual(model.menuDemo?.menu.shown.map(\.title), ["Cut", "Trim", "Play"])
        try await wait("the demo menu to grow") { self.model.menuDemo?.isGrown == true }
        XCTAssertTrue(model.panelShade.hides(0))
        XCTAssertTrue(model.panelShade.isOn)

        model.orderActions(["clips.play", "clips.cut", "clips.trim"], of: .file)
        XCTAssertEqual(model.menuDemo?.menu.shown.map(\.title), ["Play", "Cut", "Trim"])
        model.showDemo(of: .link)
        XCTAssertEqual(model.menuDemo?.menu.shown.map(\.title), ["Keep"])

        show(.general)

        XCTAssertNil(model.menuDemo)
        XCTAssertEqual(model.placements, placements)
        XCTAssertFalse(model.panelShade.isOn)
        XCTAssertFalse(model.panelShade.hides(0))
        XCTAssertNotEqual(configText, config)
        XCTAssertFalse(configText.contains("arrangement"), configText)
    }

    func testEndingArrangeRemovesTheDemoCard() async throws {
        try await arrange()
        show(.contextMenu)
        XCTAssertNotNil(model.menuDemo)

        model.closeHub(givesPanel: true)

        XCTAssertNil(model.menuDemo)
    }

    func testAThemeChipPaintsThePanelOnlyWhileAppearanceIsShownAndLeavingPaintsTheChosenTheme() async throws {
        try await arrange()
        let config = configText
        let dracula = look("Dracula")

        model.preview(dracula)
        XCTAssertNotEqual(host.paints.last, dracula.colours)

        show(.look)
        model.preview(dracula)
        XCTAssertEqual(host.paints.last, dracula.colours)
        model.preview(nil)
        XCTAssertEqual(host.paints.last, model.takenTheme.colours)

        model.preview(dracula)
        show(.general)
        XCTAssertEqual(host.paints.last, model.takenTheme.colours)
        XCTAssertEqual(configText, config)
    }

    func testAThemeChipShapesThePanelWithItsCornersAndLeavingGivesTheTakenCornersBack() async throws {
        try await arrange()
        let taken = SpotTokens.layout.radius
        let retro = look("Retro Deck", corner: 6)
        let square = look("Square", corner: 2)
        show(.look)

        model.preview(retro)
        XCTAssertEqual(SpotTokens.layout.radius, retro.layout.radius)
        XCTAssertEqual(host.paints.last, retro.colours)
        XCTAssertEqual(host.corners.last, retro.layout.radius)
        let painted = host.paints.count
        model.preview(square)
        XCTAssertEqual(SpotTokens.layout.radius, square.layout.radius)
        XCTAssertEqual(host.paints.count, painted + 1)
        XCTAssertEqual(host.corners.last, square.layout.radius)

        model.preview(nil)
        XCTAssertEqual(SpotTokens.layout.radius, taken)
        XCTAssertEqual(host.corners.last, taken)
        model.preview(retro)
        show(.general)
        XCTAssertEqual(SpotTokens.layout.radius, taken)
        XCTAssertEqual(host.corners.last, taken)
    }
}
