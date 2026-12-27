import XCTest
@testable import OpenspotCore

@MainActor
final class AttachmentMotionTests: AttachmentCase {
    private let clock = FakeClock()
    private let tab = ActionKey(name: "tab")

    override var runClock: RunClock {
        clock.value
    }

    private func openWithTwoChips() async throws {
        host.motionLength = { $0.length }
        try taker("keep", takes: "'url'")
        try taker("reader", takes: "'text'")
        try source(adds: "url=https://example.com/a title=A")
        try source("selection", adds: "text=hola app=com.apple.Safari")
        await openPanel()
        try await wait("two values") { self.chips.count == 2 && self.chips.allSatisfy { $0.value != nil } }
        try await wait("the stack at rest") {
            guard let end = self.model.attachments.stack.motion.end else { return true }
            if self.clock.time < end { self.clock.advance(by: end.timeIntervalSince(self.clock.time)) }
            return false
        }
    }

    private var pose: AttachmentLayout {
        model.attachments.stack.layout
    }

    func testATabDuringAMotionWhoseEndNeverComesLandsOnTheNewestStateWhenItsTimeEnds() async throws {
        try await openWithTwoChips()
        host.heldEnds = []

        XCTAssertTrue(model.handleKey(tab))
        let first = try XCTUnwrap(model.attachments.stack.selected)
        clock.advance(by: MotionTokens.grow / 3)
        XCTAssertTrue(model.handleKey(tab))
        let second = try XCTUnwrap(model.attachments.stack.selected)
        XCTAssertNotEqual(first, second)
        XCTAssertEqual(pose.selection, first)
        clock.advance(by: MotionTokens.grow / 3)
        XCTAssertEqual(pose.selection, first)
        clock.advance(by: MotionTokens.grow / 2)

        try await wait("the pose of the newest state") { self.pose.selection == second }
        XCTAssertTrue(pose.isSpread)
        XCTAssertTrue(model.handleKey(escape))
    }

    func testPressesDuringTheMotionFoldIntoOneStepToTheNewestState() async throws {
        try await openWithTwoChips()
        let first = pose.places[0].chip.source
        let second = pose.places[1].chip.source
        host.heldEnds = []

        XCTAssertTrue(model.handleKey(tab))
        XCTAssertTrue(model.handleKey(tab))
        XCTAssertEqual(pose.selection, first)
        XCTAssertEqual(model.attachments.stack.selected, second)
        clock.advance(by: MotionTokens.grow)

        try await wait("one step to the newest state") { self.pose.selection == second }
        XCTAssertTrue(pose.isSpread)
        XCTAssertEqual(host.motions.last, .move)
        XCTAssertTrue(model.handleKey(escape))
    }
}
