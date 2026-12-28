import XCTest
@testable import OpenspotCore

final class OneBigTextFileSpotTests: RepoSpotsCase {
    private struct Notes {
        let folder: URL
        let spot: Spot
        let script: URL

        var data: URL { folder.appendingPathComponent("data") }
        var file: URL { data.appendingPathComponent("notes.md") }
        var kept: String { (try? String(contentsOf: file, encoding: .utf8)) ?? "" }
        var toasts: String { (try? String(contentsOf: folder.appendingPathComponent("toasts"), encoding: .utf8)) ?? "" }
        var copies: [String] { ((try? FileManager.default.contentsOfDirectory(atPath: data.appendingPathComponent("copies").path)) ?? []).sorted() }

        @discardableResult
        func run(_ word: String, _ input: String..., on day: String = "2026-12-28") throws -> (code: Int32, output: String, errors: String) {
            let values = TestEnvironment.values.merging(["OPENSPOT_DATA": data.path, "NOTES_TODAY": day]) { _, new in new }
            return try script.run([word], environment: values, input: input.map { $0 + "\n" }.joined())
        }

        func field(on day: String = "2026-12-28", _ input: String...) throws -> String? {
            let page = try run("show", (["input.openspot.event=openspot.sheet.open"] + input).joined(separator: "\n"), on: day)
            return Frame(text: page.output).tree.node("notes")?.value
        }

        func keep(_ text: String) throws {
            try FileManager.default.createDirectory(at: data, withIntermediateDirectories: true)
            try text.write(to: file, atomically: false, encoding: .utf8)
        }
    }

    private func withNotes(_ body: (Notes) throws -> Void) async throws {
        let spot = try spot(named: "One Big Text File")
        try await withPrivateHome { try body(Notes(folder: $0, spot: spot, script: spot.url)) }
    }

    func testTodayHasItsHeadingInTheSheetAndTheFileGetsItOnlyWithTheFirstWords() async throws {
        try await withNotes { notes in
            try notes.keep("Ideas\n\n## 2026-12-27\n\nold\n")

            XCTAssertEqual(try notes.field(), "Ideas\n\n## 2026-12-28\n\n\n## 2026-12-27\n\nold\n")
            XCTAssertEqual(try notes.field("setting.order=At the bottom"), "Ideas\n\n## 2026-12-27\n\nold\n\n## 2026-12-28\n\n")
            XCTAssertEqual(notes.kept, "Ideas\n\n## 2026-12-27\n\nold\n")
        }
    }

    func testTheCaretStartsWhereTheNextWordsOfTodayGo() async throws {
        try await withNotes { notes in
            let ahead = { (order: String) in
                let page = Frame(text: try notes.run("show", "setting.order=\(order)").output)
                let part = try XCTUnwrap(page.parts.first { $0.id == "notes" })
                guard case .text(let text, _, _) = part.control else { return "" }
                return String(text[..<SpotPart.end(ofLine: try XCTUnwrap(part.caretLine), in: text)])
            }
            XCTAssertEqual(try ahead("At the top"), "## 2026-12-28\n\n")

            try notes.keep("Ideas\n\n## 2026-12-27\n\nold\n")
            XCTAssertEqual(try ahead("At the top"), "Ideas\n\n## 2026-12-28\n\n")
            XCTAssertEqual(try ahead("At the bottom"), "Ideas\n\n## 2026-12-27\n\nold\n\n## 2026-12-28\n\n")

            try notes.keep("## 2026-12-28\n\none\ntwo\n\n## 2026-12-27\n\nold\n")
            XCTAssertEqual(try ahead("At the top"), "## 2026-12-28\n\none\ntwo")
        }
    }

    func testALineGoesUnderTheLastWordsOfToday() async throws {
        try await withNotes { notes in
            try notes.keep("## 2026-12-27\n\nold\n")

            try notes.run("command", "input.openspot.name=note", "input.openspot.text=Call Anna")
            try notes.run("add", #"input.text=- [ ] C:\\new & more"#)

            XCTAssertEqual(notes.kept, "## 2026-12-28\n\nCall Anna\n- [ ] C:\\new & more\n\n## 2026-12-27\n\nold\n")
            XCTAssertEqual(notes.toasts, "Added to today.\nAdded to today.\n")
        }
    }

    func testTheTypedTextIsKeptAsItIsAndTheFirstWriteOfADayKeepsACopy() async throws {
        try await withNotes { notes in
            try notes.keep("## 2026-12-28\n\nmorning\n")
            _ = try notes.field()

            try notes.run("write", #"input.openspot.value=## 2026-12-28\n\nmorning\nnoon \\ day\n\n"#)
            try notes.run("write", #"input.openspot.value=## 2026-12-28\n\nnight"#)

            XCTAssertEqual(notes.kept, "## 2026-12-28\n\nnight")
            XCTAssertEqual(notes.copies, ["2026-12-28.md"])
            XCTAssertEqual(try String(contentsOf: notes.data.appendingPathComponent("copies/2026-12-28.md"), encoding: .utf8), "## 2026-12-28\n\nmorning\n")
            XCTAssertEqual(notes.toasts, "")
        }
    }

    func testAWriteOverWordsFromElsewhereKeepsACopyOfThemFirst() async throws {
        try await withNotes { notes in
            try notes.keep("## 2026-12-28\n\nmine\n")
            _ = try notes.field()
            try notes.run("write", #"input.openspot.value=## 2026-12-28\n\nmine 2"#)
            try notes.keep("## 2026-12-28\n\nfrom the phone\n")
            try notes.run("show", #"input.notes=## 2026-12-28\n\nmine 2"#)

            try notes.run("write", #"input.openspot.value=## 2026-12-28\n\nmine 3"#)

            XCTAssertEqual(notes.kept, "## 2026-12-28\n\nmine 3")
            let copies = try notes.copies.map { try String(contentsOf: notes.data.appendingPathComponent("copies/\($0)"), encoding: .utf8) }
            XCTAssertTrue(copies.contains("## 2026-12-28\n\nfrom the phone\n"), "\(copies)")
            XCTAssertTrue(notes.toasts.contains("changed outside this sheet"), notes.toasts)
        }
    }

    func testTheCopiesStayFourteen() async throws {
        try await withNotes { notes in
            for day in 1...20 {
                let date = String(format: "2026-12-%02d", day)
                try notes.run("add", "input.text=a", on: date)
            }

            XCTAssertEqual(notes.copies.count, 14)
            XCTAssertEqual(notes.copies.last, "2026-12-20.md")
        }
    }

    func testAPickedFileThatIsAwayIsNeverWritten() async throws {
        try await withNotes { notes in
            let away = notes.folder.appendingPathComponent("away/notes.md").path

            for word in ["show", "write", "add", "command"] {
                let end = try notes.run(word, "setting.file=\(away)", "input.openspot.value=a", "input.text=a", "input.openspot.text=a")
                XCTAssertTrue(end.output.hasPrefix("error=Your notes are not at"), word)
            }

            XCTAssertFalse(FileManager.default.fileExists(atPath: away))
        }
    }

    func testAPickedFileIsWrittenInPlace() async throws {
        try await withNotes { notes in
            let mine = notes.folder.appendingPathComponent("mine.md")
            try "x\n".write(to: mine, atomically: true, encoding: .utf8)
            let number = { try FileManager.default.attributesOfItem(atPath: mine.path)[.systemFileNumber] as? Int }
            let before = try number()

            try notes.run("write", "setting.file=\(mine.path)", "input.openspot.value=y")

            XCTAssertEqual(try String(contentsOf: mine, encoding: .utf8), "y")
            XCTAssertEqual(try number(), before)
            XCTAssertEqual(notes.kept, "")
        }
    }

    func testTheSearchFindsTheNewestLinesWithTheirDay() async throws {
        try await withNotes { notes in
            try notes.keep("## 2026-12-28\n\n- [x] Call *Anna*\n\n## 2026-12-20\n\nanna's hat\n")

            let found = Frame(text: try notes.run("search", "input.openspot.query=ANNA").output).items
            XCTAssertEqual(found.map(\.title), ["Call *Anna*", "anna's hat"])
            XCTAssertEqual(found.map(\.subtitle), ["2026-12-28", "2026-12-20"])
            XCTAssertEqual(try notes.run("search", "input.openspot.query=an").output, "")
        }
    }

    func testALongFileGivesThePreviewItsNewestEnd() async throws {
        try await withNotes { notes in
            let old = (1...3_000).map { "line \($0)" }.joined(separator: "\n")
            try notes.keep("## 2026-12-28\n\nnew\n\n## 2026-12-01\n\n\(old)\n")
            let shown = { (order: String) in
                let page = try notes.run("show", "setting.order=\(order)")
                return Frame(text: page.output).tree.node("notes")?.block.children.last?.value("value") ?? ""
            }

            XCTAssertTrue(try shown("At the top").hasPrefix("## 2026-12-28\n\nnew"))
            XCTAssertTrue(try shown("At the bottom").hasSuffix("line 3000"))
            XCTAssertLessThan(try shown("At the bottom").count, MarkdownBlock.limit)
        }
    }

    func testTheSheetHasNoFaults() async throws {
        try await withNotes { notes in
            let page = FrameCheck(text: try notes.run("show").output)

            XCTAssertEqual(page.partFaults, [])
            XCTAssertEqual(page.output.errors, [])
        }
    }
}
