import XCTest
@testable import OpenspotCore

@MainActor
final class RecordingDeskTests: XCTestCase {
    private final class FakeRecording: RunningRecording {
        private(set) var finishes = 0
        private var ended: @MainActor (String?) -> Void = { _ in }
        private var done: CheckedContinuation<Void, Never>?

        var status: ScreenRecording { ScreenRecording(file: "/a.mp4", seconds: 1) }

        func watch(_ ended: @escaping @MainActor (String?) -> Void) {
            self.ended = ended
        }

        func finish() async -> ScreenRecording {
            finishes += 1
            await withCheckedContinuation { done = $0 }
            return ScreenRecording(file: "/a.mp4", seconds: 9)
        }

        func end(saying fault: String?) {
            ended(fault)
        }

        func close() {
            done?.resume()
            done = nil
        }
    }

    private let desk = RecordingDesk()
    private let running = FakeRecording()

    override func setUp() async throws {
        try await desk.start { running }
    }

    func testAStopWhileMacOSEndsTheRecordingWaitsForItsFileAndSaysWhyItEnded() async throws {
        running.end(saying: "macOS stopped it.")
        try await wait("the end") { self.running.finishes == 1 }
        XCTAssertTrue(desk.isBusy)

        let stop = Task { try await desk.stop() }
        running.close()
        let recording = try await stop.value

        XCTAssertEqual(recording, ScreenRecording(file: "/a.mp4", seconds: 9, state: .ended, fault: "macOS stopped it."))
        XCTAssertEqual(running.finishes, 1)
        XCTAssertFalse(desk.isBusy)
    }

    func testTheHelperStaysBusyUntilAStoppedFileIsDoneAndEachStopGetsIt() async throws {
        let stops = [Task { try await desk.stop() }, Task { try await desk.stop() }]
        try await wait("the stop") { self.running.finishes == 1 }
        XCTAssertTrue(desk.isBusy)
        XCTAssertEqual(desk.status?.state, .recording)
        running.end(saying: "macOS stopped it.")
        running.close()

        for stop in stops {
            let recording = try await stop.value
            XCTAssertEqual(recording, ScreenRecording(file: "/a.mp4", seconds: 9))
        }
        XCTAssertEqual(running.finishes, 1)
        XCTAssertNil(desk.status)
    }

    func testARecordingThatEndedKeepsItsResultUntilAStopTakesIt() async throws {
        running.end(saying: "macOS stopped it.")
        try await wait("the end") { self.running.finishes == 1 }
        running.close()
        try await wait("the result") { self.desk.status?.state == .ended }

        let recording = try await desk.stop()

        XCTAssertEqual(recording.fault, "macOS stopped it.")
        XCTAssertNil(desk.status)
        do {
            _ = try await desk.stop()
            XCTFail("A stop with no recording gave one.")
        } catch let error as SpotError {
            XCTAssertTrue(error.reason.hasPrefix("Openspot is not recording."), error.reason)
        }
    }
}
