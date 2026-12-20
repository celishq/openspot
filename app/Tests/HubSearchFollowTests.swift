import XCTest
@testable import OpenspotCore

@MainActor
final class HubSearchFollowTests: PanelCase {
    private let clock = FakeClock()

    override var runClock: RunClock {
        clock.value
    }

    private var hub: HubBook {
        model.hub
    }

    private func arrange() async throws {
        for name in ["alpha", "alps", "alto", "beta"] {
            try script(name, toml: "title = '\(name.capitalized)'", "")
        }
        await model.reload()
        model.arrange()
        model.pick("beta")
    }

    func testKeysTypedInARowChangeOnlyTheListAndTheDetailsFollowTheFirstResultOnceAfterAPause() async throws {
        let meter = HubMeter()
        try await HubMeter.$meter.withValue(meter) {
            try await arrange()
            try await wait("the Store to list the spots of the person") { self.model.hubStore?.mine.count == 4 }
            let loads = meter.pageLoads

            for typed in ["a", "al", "alp", "alps"] {
                model.searchHub(typed)
            }

            XCTAssertEqual(hub.items.first?.id, "alps")
            XCTAssertEqual(meter.pageLoads, loads)
            XCTAssertEqual(hub.picked, "beta")
            XCTAssertEqual(hub.pickedItem?.id, "beta")
            XCTAssertEqual(model.settingsBook.page, .spotOf("beta"))
            XCTAssertEqual(model.selectedEntry?.id, "beta")
            try await wait("the pause after the last key") { self.clock.isSleeping(for: MotionTokens.searchPause) }
            clock.advance(by: MotionTokens.searchPause)
            try await wait("the details to follow the first result") { self.hub.picked == "alps" }
            XCTAssertEqual(meter.pageLoads, loads + 1)
            XCTAssertEqual(model.settingsBook.page, .spotOf("alps"))
            XCTAssertEqual(model.selectedEntry?.id, "alps")
        }
    }

    func testAnArrowOrReturnFollowsTheFirstResultAtOnce() async throws {
        try await arrange()

        model.searchHub("alt")
        XCTAssertEqual(model.takeSearchKey(ActionKey(name: "down"), editing: .none), .follow)

        XCTAssertEqual(hub.picked, "alto")
        XCTAssertEqual(model.settingsBook.page, .spotOf("alto"))
        XCTAssertNil(model.takeSearchKey(ActionKey(name: "down"), editing: .none))
        model.searchHub("alps")
        XCTAssertEqual(model.takeSearchKey(ActionKey(name: "return"), editing: .none), .follow)
        XCTAssertEqual(hub.picked, "alps")
    }

    func testAPickWhileTheSearchWaitsKeepsThePick() async throws {
        try await arrange()

        model.searchHub("al")
        model.pick("alto")
        clock.advance(by: MotionTokens.searchPause)

        XCTAssertEqual(hub.picked, "alto")
        XCTAssertEqual(model.settingsBook.page, .spotOf("alto"))
    }

    func testEachKeyFoldsOnlyTheQueryAndTheItemsOnlyOnceWhenTheListLoads() async throws {
        let meter = HubMeter()
        try await HubMeter.$meter.withValue(meter) {
            try await arrange()
            let lists = meter.listBuilds
            let folds = meter.queryFolds

            for typed in ["a", "al", "alp"] {
                model.searchHub(typed)
            }

            XCTAssertGreaterThan(lists, 0)
            XCTAssertEqual(meter.listBuilds, lists)
            XCTAssertEqual(meter.queryFolds, folds + 3)
        }
    }

    func testClearingTheSearchKeepsThePick() async throws {
        try await arrange()
        model.searchHub("al")
        model.pick("alto")

        model.searchHub("")
        clock.advance(by: MotionTokens.searchPause)

        XCTAssertNotEqual(model.takeSearchKey(ActionKey(name: "down"), editing: .none), .follow)
        XCTAssertFalse(model.hub.session.follow.isPending)
        XCTAssertEqual(hub.picked, "alto")
    }

    func testClosingWithinThePauseLeavesThePick() async throws {
        try await arrange()
        let session = model.hub.session
        model.searchHub("alt")

        model.closeHub(givesPanel: true)

        XCTAssertFalse(session.follow.isPending)
        XCTAssertEqual(hub.picked, "beta")
    }
}
