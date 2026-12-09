import XCTest
@testable import OpenspotCore

@MainActor
final class ManageSearchFollowTests: PanelCase {
    private let clock = FakeClock()

    override var runClock: RunClock {
        clock.value
    }

    private var manage: ManageBook {
        model.manage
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
        try await arrange()
        let loads = manage.meter.pageLoads

        for typed in ["a", "al", "alp", "alps"] {
            model.searchManage(typed)
        }

        XCTAssertEqual(manage.items.first?.id, "alps")
        XCTAssertEqual(manage.meter.pageLoads, loads)
        XCTAssertEqual(manage.picked, "beta")
        XCTAssertEqual(manage.pickedItem?.id, "beta")
        XCTAssertEqual(model.settingsBook.page, .spotOf("beta"))
        XCTAssertEqual(model.selectedEntry?.id, "beta")
        try await wait("the pause after the last key") { self.clock.isSleeping(for: MotionTokens.searchPause) }
        clock.advance(by: MotionTokens.searchPause)
        try await wait("the details to follow the first result") { self.manage.picked == "alps" }
        XCTAssertEqual(manage.meter.pageLoads, loads + 1)
        XCTAssertEqual(model.settingsBook.page, .spotOf("alps"))
        XCTAssertEqual(model.selectedEntry?.id, "alps")
    }

    func testAnArrowOrReturnFollowsTheFirstResultAtOnce() async throws {
        try await arrange()

        model.searchManage("alt")
        XCTAssertEqual(model.takeSearchKey(ActionKey(name: "down"), isTyping: false), .follow)

        XCTAssertEqual(manage.picked, "alto")
        XCTAssertEqual(model.settingsBook.page, .spotOf("alto"))
        XCTAssertNil(model.takeSearchKey(ActionKey(name: "down"), isTyping: false))
        model.searchManage("alps")
        XCTAssertEqual(model.takeSearchKey(ActionKey(name: "return"), isTyping: false), .follow)
        XCTAssertEqual(manage.picked, "alps")
    }

    func testAPickWhileTheSearchWaitsKeepsThePick() async throws {
        try await arrange()

        model.searchManage("al")
        model.pick("alto")
        clock.advance(by: MotionTokens.searchPause)

        XCTAssertEqual(manage.picked, "alto")
        XCTAssertEqual(model.settingsBook.page, .spotOf("alto"))
    }

    func testEachKeyFoldsOnlyTheQueryAndTheItemsOnlyOnceWhenTheListLoads() async throws {
        try await arrange()
        let lists = manage.meter.listBuilds
        let folds = manage.meter.queryFolds

        for typed in ["a", "al", "alp"] {
            model.searchManage(typed)
        }

        XCTAssertGreaterThan(lists, 0)
        XCTAssertEqual(manage.meter.listBuilds, lists)
        XCTAssertEqual(manage.meter.queryFolds, folds + 3)
    }
}
