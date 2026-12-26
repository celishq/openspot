import XCTest
@testable import OpenspotCore

@MainActor
final class HoverPointerTests: XCTestCase {
    private let clock = FakeClock()
    private var shown: SpotPlace?
    private var shows: [SpotPlace?] = []

    private lazy var pointer = HoverPointer<SpotPlace>(clock: clock.value)

    private func show(_ place: SpotPlace?) {
        shown = place
        shows.append(place)
    }

    private func enter(_ place: SpotPlace) {
        pointer.enter(place, previews: place.hasPreview, shown: shown) { [weak self] in self?.show($0) }
    }

    private func leave(_ place: SpotPlace) {
        pointer.leave(place, shown: shown) { [weak self] in self?.show($0) }
    }

    private func pass() async throws {
        try await wait("the pause") { self.clock.isSleeping(for: MotionTokens.hoverIntent) }
        clock.advance(by: MotionTokens.hoverIntent)
        try await wait("the pause to end") { !self.pointer.isPending }
    }

    func testAFirstEntryShowsAfterThePauseAndANeighbourAtOnce() async throws {
        enter(.search)
        XCTAssertEqual(shows, [])
        try await pass()
        XCTAssertEqual(shown, .search)

        enter(.menuBar)

        XCTAssertEqual(shown, .menuBar)
        XCTAssertFalse(pointer.isPending)
    }

    func testALeaveEndsThePreviewAfterThePauseUnlessARowIsEnteredFirst() async throws {
        enter(.search)
        try await pass()

        leave(.search)
        enter(.searchItems)
        XCTAssertEqual(shown, .searchItems)
        leave(.searchItems)
        try await pass()

        XCTAssertNil(shown)
    }

    func testALeaveOfARowThatIsNoLongerEnteredChangesNothing() async throws {
        enter(.search)
        try await pass()
        enter(.searchItems)

        leave(.search)

        XCTAssertEqual(shown, .searchItems)
        XCTAssertFalse(pointer.isPending)
    }

    func testAPlaceWithNoPreviewEndsTheShownOneAfterThePause() async throws {
        enter(.search)
        try await pass()

        enter(.desktop)
        XCTAssertEqual(shown, .search)
        try await pass()

        XCTAssertNil(shown)
    }
}
