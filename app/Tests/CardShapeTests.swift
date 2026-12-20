import XCTest
@testable import OpenspotCore

@MainActor
final class CardShapeTests: PanelCase {
    override func script(_ name: String, toml: String, _ body: String) throws {
        try TestSpot(toml: toml, body: "\(body)").write(to: spots.spotFile(name))
    }

    func testASizeListGivesTheFirstSizeAndArrangeOffersOnlyTheListedSizes() async throws {
        try script("alerts", toml: "title = 'Alerts'\nsize = ['strip', 'large']", "")
        try await model.reloadOnPanel()

        let card = try XCTUnwrap(model.card(id: "alerts"))
        XCTAssertEqual(card.size, .strip)
        XCTAssertEqual(model.sizes(of: card), [.strip, .large])
    }

    func testOneSizeKeepsOfferingEverySize() async throws {
        try script("wide", toml: "title = 'Wide'\nsize = 'square'", "")
        try await model.reloadOnPanel()

        let card = try XCTUnwrap(model.card(id: "wide"))
        XCTAssertEqual(card.size, .square)
        XCTAssertEqual(model.sizes(of: card), SpotSize.all)
    }

    func testAChosenSizeThatTheListLeavesOutGivesTheFirstSize() async throws {
        try script("alerts", toml: "title = 'Alerts'\nsize = ['strip', 'large']", "")
        try model.files.config.write(SpotChoices(choices: [SpotChoices.Choice(id: "alerts", size: .small)]))
        try await model.reloadOnPanel()

        XCTAssertEqual(model.card(id: "alerts")?.size, .strip)
    }
}
