import XCTest
@testable import OpenspotCore

@MainActor
final class TextFileTests: XCTestCase {
    private var folder: URL!
    private var events: [TextFile.Event] = []

    override func setUp() async throws {
        folder = try temporaryFolder()
        events = []
    }

    private var url: URL {
        folder.appendingPathComponent("notes.md")
    }

    private var kept: String? {
        try? String(contentsOf: url, encoding: .utf8)
    }

    private func write(_ text: String) throws {
        try text.write(to: url, atomically: false, encoding: .utf8)
    }

    private func open(allowed: Bool = true) async throws -> (TextFile, FakeTextSurface) {
        let path = url.path
        let place = TextFilePlace(url: url, conflictsFolder: folder.appendingPathComponent("copies")) { allowed ? path : nil }
        let file = TextFile(place, clock: RunClock()) { [weak self] in self?.events.append($0) }
        let surface = FakeTextSurface()
        file.attach(surface)
        try await wait("the file") { file.phase != .loading }
        return (file, surface)
    }

    func testTypedWordsAreSavedInPlaceOnceTheTypingPauses() async throws {
        try write("a👍b")
        let (file, surface) = try await open()
        XCTAssertEqual(surface.words, "a👍b")

        surface.type("c", in: file)
        surface.type("d", in: file)

        try await wait("the save") { self.events == [.saved] }
        XCTAssertEqual(kept, "a👍bcd")
    }

    func testAShorterTextLeavesNoOldEnd() async throws {
        try write("a long text")
        let (file, surface) = try await open()
        let change = TextChange(range: NSRange(location: 1, length: 10), words: "")

        surface.apply(change)
        file.edited(change, in: surface)
        await file.leave()

        XCTAssertEqual(kept, "a")
    }

    func testAMissingFileIsMadeByTheFirstWords() async throws {
        let (file, surface) = try await open()
        XCTAssertTrue(file.isEmpty)
        XCTAssertNil(kept)

        surface.type("a", in: file)
        await file.leave()

        XCTAssertEqual(kept, "a")
        XCTAssertFalse(file.isEmpty)
    }

    func testAChangeFromAnotherAppShowsWithNoTyping() async throws {
        try write("one\ntwo\n")
        let (file, surface) = try await open()

        try write("one\nand\ntwo\n")
        try await wait("the change in place") { surface.words == "one\nand\ntwo\n" }
        try "new\n".write(to: url, atomically: true, encoding: .utf8)
        try await wait("the replaced file") { surface.words == "new\n" }
        try write("newer\n")

        try await wait("a change of the new file") { surface.words == "newer\n" }
        XCTAssertEqual(events, [.changed, .changed, .changed])
        await file.leave()
    }

    func testChangesApartFromTheTypedWordsKeepBoth() async throws {
        try write("one\ntwo\nthree\n")
        let (file, surface) = try await open()

        surface.type("1 ", at: 0, in: file)
        try write("one\ntwo\nthree\nfour\n")
        await file.leave()

        XCTAssertEqual(kept, "1 one\ntwo\nthree\nfour\n")
        XCTAssertEqual(surface.words, kept)
        XCTAssertFalse(FileManager.default.fileExists(atPath: folder.appendingPathComponent("copies").path))
    }

    func testAChangeOfTheSameWordsIsKeptAsACopy() async throws {
        try write("one\n")
        let (file, surface) = try await open()

        let change = TextChange(range: NSRange(location: 0, length: 3), words: "mine")
        surface.apply(change)
        file.edited(change, in: surface)
        try write("theirs\n")
        await file.leave()

        XCTAssertEqual(kept, "mine\n")
        guard case .conflict(let copy)? = events.first else { return XCTFail("\(events)") }
        XCTAssertEqual(try String(contentsOf: folder.appendingPathComponent("copies/\(copy)"), encoding: .utf8), "theirs\n")
    }

    func testAnUnkeptCopyStopsTheSave() async throws {
        try write("one\n")
        try "".write(to: folder.appendingPathComponent("copies"), atomically: true, encoding: .utf8)
        let (file, surface) = try await open()

        let change = TextChange(range: NSRange(location: 0, length: 3), words: "mine")
        surface.apply(change)
        file.edited(change, in: surface)
        try write("theirs\n")
        await file.leave()

        XCTAssertEqual(kept, "theirs\n")
        XCTAssertEqual(surface.words, "mine\n")
    }

    func testTwoSurfacesShowTheSameTyping() async throws {
        try write("a")
        let (file, surface) = try await open()
        let float = FakeTextSurface()
        file.attach(float)
        XCTAssertEqual(float.words, "a")

        float.type("b", in: file)

        XCTAssertEqual(surface.words, "ab")
        file.detach(float)
        file.detach(surface)
        await file.leave()
        XCTAssertEqual(kept, "ab")
    }

    func testAFileOutOfReachOrOfNoTextIsNeverWritten() async throws {
        try Data([0xFF, 0xFE, 0x00]).write(to: url)
        let (file, surface) = try await open()
        guard case .failed = file.phase else { return XCTFail("\(file.phase)") }
        surface.type("a", in: file)
        await file.leave()
        XCTAssertEqual(try Data(contentsOf: url), Data([0xFF, 0xFE, 0x00]))

        try write("a")
        let (shut, _) = try await open(allowed: false)
        guard case .failed = shut.phase else { return XCTFail("\(shut.phase)") }
    }

    func testWordsTypedJustBeforeAQuitAreSaved() async throws {
        try write("a")
        let (file, surface) = try await open()

        surface.type("b", in: file)
        file.saveAtQuit()

        XCTAssertEqual(kept, "ab")
    }

    func testAChangeNeverCutsAnEmoji() throws {
        let change = try XCTUnwrap(TextChange(from: "a👍b", to: "a👎b"))
        XCTAssertEqual(change, TextChange(range: NSRange(location: 1, length: 2), words: "👎"))
        XCTAssertEqual(change.applied(to: "a👍b"), "a👎b")
        XCTAssertNil(TextChange(from: "é", to: "é"))
        XCTAssertNotNil(TextChange(from: "\u{e9}", to: "e\u{301}"))
    }
}
