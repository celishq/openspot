import XCTest
@testable import OpenspotCore

@MainActor
final class LookStudioTests: PanelCase {
    private var studio: LookStudio {
        model.lookStudio
    }

    private var worn: Skin? {
        Skin.worn(in: model.files.config.read())
    }

    private func arrange() async throws {
        try script("a", toml: "title = 'A'", "")
        try script("b", toml: "title = 'B'", "")
        await model.reload()
        model.arrange(at: .settings)
    }

    func testAnEditOfASpotOffThePanelOpensNothing() async throws {
        try await arrange()

        let isOpen = await studio.edit(spot: "gone")

        XCTAssertFalse(isOpen)
        XCTAssertNil(model.lookCard)
    }

    func testAnEditOfASpotPicksItsCardAndOpensAppearance() async throws {
        try await arrange()

        let isOpen = await studio.edit(spot: "a")

        XCTAssertTrue(isOpen)
        XCTAssertEqual(model.lookCard, "a")
        XCTAssertTrue(model.isLookShown)
    }

    func testThePanelIsMadeOnceAndWornAndTheSettingsBookFlushesItsEdits() async throws {
        try await arrange()

        let shelf = await studio.ensurePanel()
        let made = try XCTUnwrap(shelf.panel)
        await studio.ensurePanel()
        await model.settingsBook.flushLook?()

        XCTAssertEqual(studio.shelf.panel?.folder, made.folder)
        XCTAssertEqual(worn?.folder.standardizedFileURL, made.folder.standardizedFileURL)
        XCTAssertEqual(studio.shelf.target, .panel)
    }

    func testTheColoursOfACardMakeItsOwnLookAndTheCardTintsOnlyItsBackground() async throws {
        try await arrange()
        await studio.ensurePanel()
        let red = try XCTUnwrap(ThemeColor(text: "#FF0000"))

        await studio.colours(of: .card("a"), isDark: true, to: [.background: "#FF0000", .text: "#FF0000"])
        await studio.close()

        let look = try XCTUnwrap(studio.shelf.skin)
        XCTAssertEqual(studio.shelf.target, .card("a"))
        XCTAssertFalse(studio.shelf.follows)
        XCTAssertEqual(look.colours.colour(.background, isDark: true), red.with(alpha: SpotTokens.lookCardTint))
        XCTAssertEqual(look.colours.colour(.text, isDark: true), red)
        XCTAssertEqual(worn?.cardLooks["a"], .worn(look.name))
    }

    func testAllSpotsGivesACardThePanelsLookAgain() async throws {
        try await arrange()
        await studio.ensurePanel()
        await studio.colours(of: .card("a"), isDark: false, to: [.selection: "#00FF00"])

        await studio.useAll(.card("a"))
        await studio.close()

        XCTAssertTrue(studio.shelf.follows)
        XCTAssertNil(worn?.cardLooks["a"])
    }
}
