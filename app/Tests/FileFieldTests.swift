import XCTest
@testable import OpenspotCore

@MainActor
final class FileFieldTests: PanelCase {
    private func note(_ path: String) async throws {
        try script("note", toml: "title = 'Note'\n\n[actions.saved]\n\n\(TestSpot.sheet)", "case \"$1\" in saved) cat > \"$OPENSPOT_DATA/told\" ;; *) printf 'frame=\\nclass=gap-inner\\n\\nfield=note\\ntype=file\\nvariant=multiline\\naction=saved\\nvalue=%s\\n' \"\(path)\" ;; esac")
        await model.reload()
        model.press("note")
        try await wait("the file") { self.model.runsByID["note"]?.textFiles["note"].map { $0.phase != .loading } == true }
    }

    private var data: URL {
        get throws { URL(fileURLWithPath: try XCTUnwrap(ScriptProcess.environment(base: model.runs.environment, app: "", dataName: "note")["OPENSPOT_DATA"])) }
    }

    func testASaveTellsTheSpotThePathAlsoAsTheSheetCloses() async throws {
        try await note("$OPENSPOT_DATA/a.md")
        let file = try XCTUnwrap(model.runsByID["note"]?.textFiles["note"])
        let surface = FakeTextSurface()
        file.attach(surface)

        surface.type("words", in: file)
        XCTAssertTrue(model.stepBack())

        let path = try data.appendingPathComponent("a.md")
        try await wait("the told path") { (try? String(contentsOf: self.data.appendingPathComponent("told"), encoding: .utf8))?.contains("input.openspot.value=\(path.path)") == true }
        XCTAssertEqual(try String(contentsOf: path, encoding: .utf8), "words")
        XCTAssertEqual(model.runsByID["note"]?.textFiles.isEmpty, true)
    }

    func testAConflictKeepsTheOtherVersionApartFromTheCopiesOfTheSpot() async throws {
        try await note("$([ -f \"$OPENSPOT_DATA/a.md\" ] || printf old > \"$OPENSPOT_DATA/a.md\"; echo $OPENSPOT_DATA/a.md)")
        let copies = try data.appendingPathComponent("copies")
        try FileManager.default.createDirectory(at: copies, withIntermediateDirectories: true)
        for day in 10..<24 { try "kept".write(to: copies.appendingPathComponent("2020-01-\(day).md"), atomically: true, encoding: .utf8) }
        let file = try XCTUnwrap(model.runsByID["note"]?.textFiles["note"])
        let surface = FakeTextSurface()
        file.attach(surface)

        let change = TextChange(range: NSRange(location: 0, length: 3), words: "mine")
        surface.apply(change)
        file.edited(change, in: surface)
        try "theirs".write(to: try data.appendingPathComponent("a.md"), atomically: true, encoding: .utf8)
        await file.save().value

        let names = { (folder: URL) in ((try? FileManager.default.contentsOfDirectory(atPath: folder.path)) ?? []).filter { $0.hasSuffix(".md") } }
        XCTAssertEqual(names(copies).count, 14)
        XCTAssertEqual(names(try data.appendingPathComponent("conflicts")).count, 1)
        guard case .url(let kept)? = host.toasts.last?.note.fix else { return XCTFail("No way to the other version") }
        XCTAssertEqual(try String(contentsOf: kept, encoding: .utf8), "theirs")
    }

    func testAFileOutsideWhatTheSpotMayWriteStaysShut() async throws {
        let secret = homeFolder.appendingPathComponent("secret.txt")
        try "secret".write(to: secret, atomically: true, encoding: .utf8)

        try await note(secret.path)
        guard case .failed? = model.runsByID["note"]?.textFiles["note"]?.phase else { return XCTFail("The file opened") }

        try await note("$(ln -sf '\(secret.path)' \"$OPENSPOT_DATA/link\"; echo $OPENSPOT_DATA/link)")
        guard case .failed? = model.runsByID["note"]?.textFiles["note"]?.phase else { return XCTFail("The link opened") }
    }

    func testAFileFieldNeedsAWholePath() {
        let faults = { (value: String) in FrameCheck(text: "frame=\nclass=gap-inner\n\nfield=note\ntype=file\nvariant=multiline\nvalue=\(value)\n").partFaults.count }

        XCTAssertEqual(faults("/tmp/a.md"), 0)
        XCTAssertEqual(faults("a.md"), 1)
    }
}
