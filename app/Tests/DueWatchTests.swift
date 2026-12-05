import XCTest
@testable import OpenspotCore

@MainActor
final class DueWatchTests: XCTestCase {
    func testAWatchWhoseTaskStartsAfterTheClockMovedPastItsDueStillEnds() async throws {
        let clock = FakeClock()
        let watch = DueWatch(clock: clock.value)
        var ended = false

        watch.wait(until: clock.time.addingTimeInterval(40)) { ended = true }
        clock.advance(by: 45)

        try await wait("the end of the watch", seconds: 5) { ended }
    }

    func testAWatchWhoseTaskStartsLateEndsAtItsDueNotLater() async throws {
        let clock = FakeClock()
        let watch = DueWatch(clock: clock.value)
        var ended = false

        watch.wait(until: clock.time.addingTimeInterval(40)) { ended = true }
        clock.advance(by: 20)
        try await wait("the watch's sleep") { clock.isSleeping(for: 20) }
        clock.advance(by: 20)

        try await wait("the end of the watch", seconds: 5) { ended }
    }
}
