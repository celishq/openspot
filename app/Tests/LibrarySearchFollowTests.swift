import XCTest
@testable import OpenspotCore

@MainActor
final class LibrarySearchFollowTests: PanelCase {
    private let clock = FakeClock()

    override var runClock: RunClock {
        clock.value
    }

    private var library: LibraryBook {
        model.library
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
        let meter = LibraryMeter()
        try await LibraryMeter.$meter.withValue(meter) {
            try await arrange()
            let loads = meter.pageLoads

            for typed in ["a", "al", "alp", "alps"] {
                model.searchLibrary(typed)
            }

            XCTAssertEqual(library.items.first?.id, "alps")
            XCTAssertEqual(meter.pageLoads, loads)
            XCTAssertEqual(library.picked, "beta")
            XCTAssertEqual(library.pickedItem?.id, "beta")
            XCTAssertEqual(model.settingsBook.page, .spotOf("beta"))
            XCTAssertEqual(model.selectedEntry?.id, "beta")
            try await wait("the pause after the last key") { self.clock.isSleeping(for: MotionTokens.searchPause) }
            clock.advance(by: MotionTokens.searchPause)
            try await wait("the details to follow the first result") { self.library.picked == "alps" }
            XCTAssertEqual(meter.pageLoads, loads + 1)
            XCTAssertEqual(model.settingsBook.page, .spotOf("alps"))
            XCTAssertEqual(model.selectedEntry?.id, "alps")
        }
    }

    func testAnArrowOrReturnFollowsTheFirstResultAtOnce() async throws {
        try await arrange()

        model.searchLibrary("alt")
        XCTAssertEqual(model.takeSearchKey(ActionKey(name: "down"), editing: .none), .follow)

        XCTAssertEqual(library.picked, "alto")
        XCTAssertEqual(model.settingsBook.page, .spotOf("alto"))
        XCTAssertNil(model.takeSearchKey(ActionKey(name: "down"), editing: .none))
        model.searchLibrary("alps")
        XCTAssertEqual(model.takeSearchKey(ActionKey(name: "return"), editing: .none), .follow)
        XCTAssertEqual(library.picked, "alps")
    }

    func testAPickWhileTheSearchWaitsKeepsThePick() async throws {
        try await arrange()

        model.searchLibrary("al")
        model.pick("alto")
        clock.advance(by: MotionTokens.searchPause)

        XCTAssertEqual(library.picked, "alto")
        XCTAssertEqual(model.settingsBook.page, .spotOf("alto"))
    }

    func testEachKeyFoldsOnlyTheQueryAndTheItemsOnlyOnceWhenTheListLoads() async throws {
        let meter = LibraryMeter()
        try await LibraryMeter.$meter.withValue(meter) {
            try await arrange()
            let lists = meter.listBuilds
            let folds = meter.queryFolds

            for typed in ["a", "al", "alp"] {
                model.searchLibrary(typed)
            }

            XCTAssertGreaterThan(lists, 0)
            XCTAssertEqual(meter.listBuilds, lists)
            XCTAssertEqual(meter.queryFolds, folds + 3)
        }
    }

    func testClearingTheSearchKeepsThePick() async throws {
        try await arrange()
        model.searchLibrary("al")
        model.pick("alto")

        model.searchLibrary("")
        clock.advance(by: MotionTokens.searchPause)

        XCTAssertNotEqual(model.takeSearchKey(ActionKey(name: "down"), editing: .none), .follow)
        XCTAssertFalse(model.library.session.follow.isPending)
        XCTAssertEqual(library.picked, "alto")
    }

    func testClosingWithinThePauseLeavesThePick() async throws {
        try await arrange()
        let session = model.library.session
        model.searchLibrary("alt")

        model.endArranging()

        XCTAssertFalse(session.follow.isPending)
        XCTAssertEqual(library.picked, "beta")
    }
}
