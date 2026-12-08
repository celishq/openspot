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
        model.open(place: .installed)
    }

    private func look(_ name: String) -> ListedTheme {
        var choices = ThemeValues()
        choices[ThemeKey(section: "look", key: "glass")] = .string("clear")
        return ListedTheme(name: name, isBuiltIn: true, isUsed: false, colours: Theme.Colours(choices: choices, exact: ThemeValues()), layout: Theme.Layout())
    }

    func testTheContextMenuPageShowsADemoCardWithTheMenuInItsOrderAndLeavingItPutsThePanelBack() async throws {
        try await arrange()
        let placements = model.placements
        let config = configText

        model.pick(SettingsPage.Section.contextMenu.rawValue)

        XCTAssertEqual(model.menuDemo?.type, .file)
        XCTAssertEqual(model.menuDemo?.menu.shown.map(\.title), ["Cut", "Trim", "Play"])
        try await wait("the demo menu to grow") { self.model.menuDemo?.isGrown == true }
        XCTAssertTrue(model.panelShade.hides(0))
        XCTAssertTrue(model.panelShade.isOn)

        model.orderActions(["clips.play", "clips.cut", "clips.trim"], of: .file)
        XCTAssertEqual(model.menuDemo?.menu.shown.map(\.title), ["Play", "Cut", "Trim"])
        model.showDemo(of: .link)
        XCTAssertEqual(model.menuDemo?.menu.shown.map(\.title), ["Keep"])

        model.pick(SettingsPage.Section.general.rawValue)

        XCTAssertNil(model.menuDemo)
        XCTAssertEqual(model.placements, placements)
        XCTAssertFalse(model.panelShade.isOn)
        XCTAssertFalse(model.panelShade.hides(0))
        XCTAssertNotEqual(configText, config)
        XCTAssertFalse(configText.contains("arrangement"), configText)
    }

    func testEndingArrangeRemovesTheDemoCard() async throws {
        try await arrange()
        model.pick(SettingsPage.Section.contextMenu.rawValue)
        XCTAssertNotNil(model.menuDemo)

        model.endArranging()

        XCTAssertNil(model.menuDemo)
    }

    func testAThemeChipPaintsThePanelOnlyWhileAppearanceIsShownAndLeavingPaintsTheChosenTheme() async throws {
        try await arrange()
        let config = configText
        let dracula = look("Dracula")

        model.preview(dracula)
        XCTAssertNotEqual(host.paints.last, dracula.colours)

        model.pick(SettingsPage.Section.look.rawValue)
        model.preview(dracula)
        XCTAssertEqual(host.paints.last, dracula.colours)
        model.preview(nil)
        XCTAssertEqual(host.paints.last, model.takenTheme.colours)

        model.preview(dracula)
        model.pick(SettingsPage.Section.general.rawValue)
        XCTAssertEqual(host.paints.last, model.takenTheme.colours)
        XCTAssertEqual(configText, config)
    }
}
