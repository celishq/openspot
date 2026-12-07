import XCTest
@testable import OpenspotCore

@MainActor
final class ArrangeStoreTests: PanelCase {
    private var shop: URL {
        folder.appendingPathComponent("store", isDirectory: true)
    }

    override var environment: [String: String] {
        super.environment.merging(["OPENSPOT_STORE": shop.path]) { _, new in new }
    }

    override func setUpFolder() throws {
        try "#!/bin/sh\necho one\n".writeScript(to: shop.appendingPathComponent("clock.spot/clock.sh"), toml: "title = 'Clock'\ndetail = 'Tells the time'")
        try "#!/bin/sh\necho one\n".writeScript(to: shop.appendingPathComponent("paste.spot/paste.sh"), toml: "title = 'Paste'")
    }

    private var listed: [String] {
        model.arrangeStore?.cards.map(\.id) ?? []
    }

    private func arrange() async throws {
        try TestSpot(toml: "title = 'Clockwork'", body: "").write(to: spots.spotFile("clockwork"))
        try TestSpot(toml: "title = 'Notes'", body: "").write(to: spots.spotFile("notes"))
        await model.reload()
        model.takeOffPanel("clockwork")
        model.takeOffPanel("notes")
        model.shelf.place(screen: CGSize(width: 1440, height: 900), windowOrigin: CGPoint(x: 520, y: 40))
        model.arrange()
    }

    func testArrangeListsTheSpotsOfTheBuiltInStore() async throws {
        try await arrange()

        try await wait("the store lists its spots", until: { Set(listed) == ["clock", "paste"] })
    }

    func testTheFieldFiltersYourSpotsAndTheStoreAlike() async throws {
        try await arrange()
        try await wait("the store lists its spots", until: { listed.count == 2 })

        model.searchShelf("clock")

        XCTAssertEqual(model.shelf.spots.map(\.id), ["clockwork"])
        XCTAssertEqual(listed, ["clock"])
    }

    func testTheStoreGoesWhenArrangeEnds() async throws {
        try await arrange()
        try await wait("the store lists its spots", until: { !listed.isEmpty })

        model.endArranging(moving: false)

        XCTAssertNil(model.arrangeStore)
    }

    func testAStoreSpotInstalledFromItsPageInArrangeLandsFirstOnThePanel() async throws {
        try await arrange()
        let store = try XCTUnwrap(model.arrangeStore)
        try await wait("the store lists its spots", until: { listed.count == 2 })

        await store.open("clock", isModal: true)
        XCTAssertTrue(store.isModal)
        await store.installPage()

        try await wait("clock lands first on the panel", until: { model.visible.first?.id == "clock" })
        XCTAssertFalse(store.isModal)
    }
}
