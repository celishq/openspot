import XCTest
import os
@testable import OpenspotCore

final class InletTests: XCTestCase {
    private var ends: [Int32] = [-1, -1]
    private let queue = DispatchQueue(label: "inlet test")
    private var inlet: Inlet!

    override func setUp() {
        ends = [-1, -1]
        XCTAssertEqual(pipe(&ends), 0)
        _ = fcntl(ends[0], F_SETFL, fcntl(ends[0], F_GETFL) | O_NONBLOCK)
        inlet = Inlet(descriptor: ends[0], queue: queue)
    }

    override func tearDown() {
        if ends[1] >= 0 { Darwin.close(ends[1]) }
        queue.sync { inlet.close() }
    }

    private func endWriting() {
        Darwin.close(ends[1])
        ends[1] = -1
    }

    func testTheInputGivesEachChunkOnceItComesAndNothingAtItsEnd() async throws {
        XCTAssertEqual(write(ends[1], "ab", 2), 2)
        let first = await inlet.next()
        XCTAssertEqual(write(ends[1], "cd", 2), 2)
        let second = await inlet.next()
        endWriting()
        let end = await inlet.next()

        XCTAssertEqual(first, Data("ab".utf8))
        XCTAssertEqual(second, Data("cd".utf8))
        XCTAssertNil(end)
    }

    func testAWholeReadAfterAChunkGetsOnlyWhatIsLeftAndASecondGetsNothing() async throws {
        XCTAssertEqual(write(ends[1], "ab", 2), 2)
        let first = await inlet.next()
        XCTAssertEqual(write(ends[1], "cdef", 4), 4)
        endWriting()
        let rest = await inlet.bytes()
        let again = await inlet.bytes()
        let end = await inlet.next()

        XCTAssertEqual(first, Data("ab".utf8))
        XCTAssertEqual(rest, Data("cdef".utf8))
        XCTAssertEqual(again, Data())
        XCTAssertNil(end)
    }

    func testAWriterIsHeldBackByASlowReaderAndEveryByteArrives() async throws {
        let piece = 65_536
        let total = 64 * piece
        let sent = Data((0..<total).map { UInt8(truncatingIfNeeded: $0 &* 31) })
        let written = OSAllocatedUnfairLock(initialState: 0)
        let writer = ends[1]
        ends[1] = -1
        DispatchQueue.global().async {
            sent.withUnsafeBytes { raw in
                var offset = 0
                while offset < total {
                    let count = Darwin.write(writer, raw.baseAddress! + offset, min(piece, total - offset))
                    guard count > 0 else { break }
                    offset += count
                    let done = offset
                    written.withLock { $0 = done }
                }
            }
            Darwin.close(writer)
        }

        var taken = Data()
        var mostAhead = 0
        while let chunk = await inlet.next() {
            taken.append(chunk)
            mostAhead = max(mostAhead, written.withLock { $0 } - taken.count)
        }

        XCTAssertEqual(taken, sent)
        XCTAssertLessThanOrEqual(mostAhead, 8 * piece)
    }
}
