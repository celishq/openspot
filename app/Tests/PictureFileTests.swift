import Synchronization
import XCTest
@testable import OpenspotCore

final class PictureFileTests: XCTestCase {
    private var folder: URL!

    override func setUpWithError() throws {
        folder = try temporaryFolder()
    }

    private func firstChange(of file: URL, writing write: @escaping @Sendable () throws -> Void) async throws -> Double?? {
        let changes = PictureFile(path: file.path).changes
        let first = Mutex<Double??>(nil)
        let next = Task {
            for await time in changes {
                first.withLock { $0 = time }
                return
            }
        }
        defer { next.cancel() }
        try await wait("the first change of the picture") {
            XCTAssertNoThrow(try write())
            return first.withLock { $0 } != nil
        }
        return first.withLock { $0 }
    }

    func testAPictureThatAppearsAfterItsAnswerGivesItsTime() async throws {
        let file = folder.appendingPathComponent("cover.png")

        let time = try await firstChange(of: file) { try Data([1]).write(to: file, options: .atomic) }

        XCTAssertNotNil(try XCTUnwrap(time))
    }

    func testAPictureWrittenInPlaceGivesItsNewTime() async throws {
        let file = folder.appendingPathComponent("cover.png")
        try Data([1]).write(to: file)
        try FileManager.default.setAttributes([.modificationDate: Date(timeIntervalSince1970: 1_700_000_000)], ofItemAtPath: file.path)

        let time = try await firstChange(of: file) {
            let handle = try FileHandle(forWritingTo: file)
            try handle.write(contentsOf: Data([2, 3]))
            try handle.close()
        }

        let changed = try XCTUnwrap(try XCTUnwrap(time))
        XCTAssertGreaterThan(changed, 1_700_000_000)
    }
}
