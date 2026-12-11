import XCTest
import os
@testable import OpenspotCore

final class DataStreamTests: XCTestCase {
    func testAWholeReadAfterTheChunkGetsNothing() async {
        let stream = DataStream("abc")

        let first = await stream.next()
        let rest = await stream.bytes()

        XCTAssertEqual(first, Data("abc".utf8))
        XCTAssertEqual(rest, Data())
    }

    func testASecondWholeReadGetsNothingAndTheSourceIsReadOnce() async {
        let reads = OSAllocatedUnfairLock(initialState: 0)
        let stream = DataStream {
            reads.withLock { $0 += 1 }
            return Data("abc".utf8)
        }

        let first = await stream.bytes()
        let second = await stream.bytes()
        let text = await stream.text()
        let end = await stream.next()

        XCTAssertEqual(first, Data("abc".utf8))
        XCTAssertEqual(second, Data())
        XCTAssertEqual(text, "")
        XCTAssertNil(end)
        XCTAssertEqual(reads.withLock { $0 }, 1)
    }
}
