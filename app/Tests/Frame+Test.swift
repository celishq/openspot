import XCTest
@testable import OpenspotCore

extension Frame {
    init(known text: String, kinds: [BlockKind] = BlockKind.all, file: StaticString = #filePath, line: UInt = #line) {
        self.init(text: text, kinds: kinds)
        XCTAssertEqual(unknownKeys, [], "a frame drops keys its kinds do not take", file: file, line: line)
    }

    func part(_ id: String) -> SpotPart? {
        parts.first { $0.id == id }
    }
}
