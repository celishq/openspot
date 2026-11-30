import XCTest
@testable import OpenspotCore

final class FileCallTests: XCTestCase {
    private final class Acts: @unchecked Sendable {
        private let lock = NSLock()
        private var kept: [String] = []

        var all: [String] { lock.withLock { kept } }

        func keep(_ act: String) {
            lock.withLock { kept.append(act) }
        }
    }

    private func answer(_ arguments: [String], in folder: URL, acts: Acts) async throws -> CommandAnswer {
        let mac = Mac(
            openFiles: { files in acts.keep("open " + files.map(\.lastPathComponent).joined(separator: " ")) },
            revealFiles: { files in acts.keep("reveal " + files.map(\.lastPathComponent).joined(separator: " ")) }
        )
        let api = CommandAPI(mac: mac, places: .test(["OPENSPOT_CONFIG": folder.path]))
        return try await XCTUnwrap(api.work(for: .test(arguments, in: ["PWD": folder.path]), input: { "" }))()
    }

    func testFileOpenOpensEachFileAndRevealShowsThemInFinder() async throws {
        let folder = try temporaryFolder()
        try "a".write(to: folder.appendingPathComponent("a.txt"), atomically: true, encoding: .utf8)
        try "b".write(to: folder.appendingPathComponent("b.pdf"), atomically: true, encoding: .utf8)
        let acts = Acts()

        let opened = try await answer(["file", "open", "a.txt", folder.appendingPathComponent("b.pdf").path], in: folder, acts: acts)
        let revealed = try await answer(["file", "open", "--reveal", "a.txt", "b.pdf"], in: folder, acts: acts)

        XCTAssertEqual([opened.code, revealed.code], [0, 0])
        XCTAssertEqual(acts.all, ["open a.txt b.pdf", "reveal a.txt b.pdf"])
    }

    func testFileOpenOfAMissingFileFailsAndOpensNothing() async throws {
        let folder = try temporaryFolder()
        try "a".write(to: folder.appendingPathComponent("a.txt"), atomically: true, encoding: .utf8)
        let acts = Acts()

        let missing = try await answer(["file", "open", "a.txt", "gone.txt"], in: folder, acts: acts)

        XCTAssertNotEqual(missing.code, 0)
        XCTAssertEqual(missing.errors, "Openspot cannot find gone.txt. Check the path, or copy the file again.\n")
        XCTAssertEqual(acts.all, [])
    }
}
