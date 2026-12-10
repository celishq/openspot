import XCTest
@testable import OpenspotCore

final class InletTests: XCTestCase {
    func testTheInputGivesEachChunkOnceItComesAndNothingAtItsEnd() async throws {
        var ends: [Int32] = [-1, -1]
        XCTAssertEqual(pipe(&ends), 0)
        _ = fcntl(ends[0], F_SETFL, fcntl(ends[0], F_GETFL) | O_NONBLOCK)
        let queue = DispatchQueue(label: "inlet test")
        let inlet = Inlet(descriptor: ends[0], queue: queue)
        defer { queue.async { inlet.close() } }

        XCTAssertEqual(write(ends[1], "ab", 2), 2)
        let first = await inlet.next()
        XCTAssertEqual(write(ends[1], "cd", 2), 2)
        let second = await inlet.next()
        Darwin.close(ends[1])
        let end = await inlet.next()

        XCTAssertEqual(first, Data("ab".utf8))
        XCTAssertEqual(second, Data("cd".utf8))
        XCTAssertNil(end)
    }
}
