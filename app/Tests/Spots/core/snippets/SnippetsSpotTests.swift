import XCTest
@testable import OpenspotCore

final class SnippetsSpotTests: RepoSpotsCase {
    func testAConfigPathHoldsTheDataOfASpot() async throws {
        let snippets = try shipped("Snippets")
        try await withPrivateHome { folder in
            let config = folder.appendingPathComponent("debug-config")
            try await TestEnvironment.with(["OPENSPOT_CONFIG": config.path]) {
                let new = try await self.action("new", of: snippets)
                let (form, page) = try await self.pushedForm(new, of: snippets, item: nil, in: folder)
            var draft = FormDraft(form: form)
                draft.set("A", for: "title")
                draft.set("B", for: "content")

                _ = try await snippets.submit(new, item: nil, draft: draft, page: page, timeout: 60)
            }

            XCTAssertTrue(FileManager.default.fileExists(atPath: config.appendingPathComponent("data/snippets/snippets.json").path))
            XCTAssertFalse(FileManager.default.fileExists(atPath: folder.appendingPathComponent(".config").path))
        }
    }

    private static func add(_ title: String, _ content: String, to snippets: Spot) async throws {
        try await snippets.perform("new", input: "input.title=\(title)\ninput.content=\(content)\n", timeout: 60)
    }

    private func titles(of snippets: Spot) async throws -> [String] {
        try await snippets.items(timeout: 60).items.map(\.title)
    }

    func testAChangeThatFailsLeavesTheListAsItWas() async throws {
        let snippets = try shipped("Snippets")
        try await withPrivateHome { folder in
            try await Self.add("A", "one", to: snippets)
            FileManager.default.createFile(atPath: folder.appendingPathComponent("write-fails").path, contents: nil)
            let run = try self.read("selected", in: folder).trimmingCharacters(in: .newlines)

            for (word, input) in [("new", "input.title=B\ninput.content=two\n"), ("save", "input.text=two\n"), ("edit", "input.openspot.item=\(run)\ninput.title=B\ninput.content=two\n"), ("move", "input.openspot.item=\(run)\ninput.openspot.after=\(run)\n"), ("delete", "input.openspot.item=\(run)\n")] {
                do {
                    try await snippets.perform(word, input: input, timeout: 60)
                    XCTFail("\(word) did not fail")
                } catch let error as SpotError {
                    XCTAssertEqual(error.reason, "Openspot couldn't change your snippets, so the list is as it was.", word)
                }
            }

            let left = try await self.titles(of: snippets)
            XCTAssertEqual(left, ["A"])
        }
    }

    func testATextLongerThanAnArgumentIsKeptWhole() async throws {
        let snippets = try shipped("Snippets")
        try await withPrivateHome { folder in
            try await Self.add("A", "one", to: snippets)
            let long = String(repeating: "0123456789abcde ", count: 80_000)

            try await Self.add("Long", long, to: snippets)
            let run = try XCTUnwrap(try self.read("selected", in: folder).split(separator: "\n").last.map(String.init))
            try await snippets.perform("press", input: "input.openspot.item=\(run)\n", timeout: 60)
            let kept = try await self.titles(of: snippets)

            XCTAssertEqual(kept, ["A", "Long"])
            XCTAssertEqual(try self.read("clipboard", in: folder).count, long.count)
        }
    }

    func testTwoChangesAtOnceBothLand() async throws {
        let snippets = try shipped("Snippets")
        try await withPrivateHome { folder in
            try await Self.add("A", "one", to: snippets)
            let runs = await Self.runs(of: snippets)

            async let first = runs.answer(of: snippets, "new", input: "input.title=B\ninput.content=two\n", limit: 60)
            async let second = runs.answer(of: snippets, "new", input: "input.title=C\ninput.content=three\n", limit: 60)
            _ = try await (first, second)

            let kept = try await self.titles(of: snippets)
            XCTAssertEqual(Set(kept), ["A", "B", "C"])
            XCTAssertEqual(kept.count, 3)
        }
    }

    func testEachOfTheFirstNineSnippetsTakesItsNumberKey() async throws {
        let snippets = try shipped("Snippets")
        try await withPrivateHome { folder in
            let new = try await self.action("new", of: snippets)
            let (form, page) = try await self.pushedForm(new, of: snippets, item: nil, in: folder)
            var draft = FormDraft(form: form)
            draft.set("A", for: "title")
            draft.set("B", for: "content")
            _ = try await snippets.submit(new, item: nil, draft: draft, page: page, timeout: 60)

            let frame = try await snippets.items(timeout: 60)

            XCTAssertTrue(frame.hotkeys)
            XCTAssertEqual(frame.items.map(\.title), ["A"])
        }
    }

    func testNewTakesTheTextOfASlashCommandAsItsText() async throws {
        let snippets = try shipped("Snippets")
        try await withPrivateHome { folder in
            let new = try await self.action("new", of: snippets)
            XCTAssertEqual(new.placeholder, "Text to keep")

            XCTAssertEqual((try? snippets.action("new"))?.textInput?.name, "content")
            XCTAssertFalse(try snippets.action("new").lacksInput)

            for input in ["", "input.content=hello there\n"] {
                let form = try await self.pushedForm(new, of: snippets, item: nil, input: input, in: folder).form
                XCTAssertEqual(form.title, "New snippet")
                XCTAssertEqual(form.fields.map(\.label), ["Text", "Name", "Fill in {gaps}"])
                XCTAssertEqual(form.fields.map(\.type), [.multiline, .text, .switch])
                XCTAssertEqual(form.fields.map { $0.required == true }, [true, false, false])
                XCTAssertEqual(form.fields.last?.value, "true")
                XCTAssertEqual(FormDraft(form: form).values["content"] ?? "", input.isEmpty ? "" : "hello there")
            }
        }
    }

    func testSnippetsKeepsExactTextThroughNewCopyEditPasteAndDelete() async throws {
        let snippets = try shipped("Snippets")
        let text = "Say \"héllo\" \\ now\n\tthen $HOME\n"
        try await withPrivateHome { folder in
            let empty = try await snippets.items(timeout: 60)
            XCTAssertEqual(empty.items, [])

            let new = try await action("new", of: snippets)
            let (form, page) = try await self.pushedForm(new, of: snippets, item: nil, in: folder)
            var draft = FormDraft(form: form)
            draft.set("Hello", for: "title")
            draft.set(text, for: "content")
            _ = try await snippets.submit(new, item: nil, draft: draft, page: page, timeout: 60)
            let run = try self.read("selected", in: folder).trimmingCharacters(in: .newlines)

            let lines = try await snippets.items(timeout: 60)
            XCTAssertEqual(lines.errors, [])
            let item = try XCTUnwrap(lines.items.first)
            XCTAssertEqual(item.run, run)
            XCTAssertEqual(item.title, "Hello")
            XCTAssertEqual(item.subtitle, "Say \"héllo\" \\ now then $HOME ")

            try await snippets.perform("press", input: "input.openspot.item=\(item.run)\n", timeout: 60)
            XCTAssertEqual(try self.read("clipboard", in: folder), text)

            let edit = try await action("edit", of: snippets)
            let (filled, editPage) = try await self.pushedForm(edit, of: snippets, item: item, in: folder)
            XCTAssertEqual(filled.title, "Edit snippet")
            XCTAssertEqual(filled.fields.map(\.value), [text, "Hello", "true"])
            var changed = FormDraft(form: filled)
            changed.set("Changed", for: "title")
            _ = try await snippets.submit(edit, item: nil, draft: changed, page: editPage, timeout: 60)
            XCTAssertEqual(try self.read("routes", in: folder), "route push \(page) --title New snippet\nroute back\nroute push \(editPage) --title Edit snippet\nroute back\n")
            XCTAssertEqual(try self.read("selected", in: folder), "\(run)\n\(run)\n")
            let edited = try await snippets.items(timeout: 60).items
            XCTAssertEqual(edited.map(\.title), ["Changed"])

            try "before".write(to: folder.appendingPathComponent("clipboard"), atomically: true, encoding: .utf8)
            try await snippets.perform("paste", input: "input.openspot.item=\(item.run)\n", timeout: 60)
            XCTAssertEqual(try self.read("pasted", in: folder), text)
            XCTAssertEqual(try self.read("clipboard", in: folder), "before")
            XCTAssertFalse(FileManager.default.fileExists(atPath: folder.appendingPathComponent("direct").path))

            try await snippets.perform("delete", input: "input.openspot.item=\(item.run)\n", timeout: 60)
            let gone = try await snippets.items(timeout: 60).items
            XCTAssertEqual(gone, [])
        }
    }

    func testASnippetKeptBeforeGapsStaysAsItIsUntilItsSwitchIsOn() async throws {
        let snippets = try shipped("Snippets")
        try await withPrivateHome { folder in
            try self.keep(#"[{"id":"1","title":"Code","content":"Hi {name}"}]"#, of: "snippets", in: folder)
            let kept = try await snippets.items(timeout: 60).items
            let item = try XCTUnwrap(kept.first)
            XCTAssertNil(item.placeholder)
            XCTAssertNil(item.act)
            try await snippets.perform("press", input: "input.openspot.item=1\n", timeout: 60)
            XCTAssertEqual(try self.read("clipboard", in: folder), "Hi {name}")

            let edit = try await self.action("edit", of: snippets)
            let (form, page) = try await self.pushedForm(edit, of: snippets, item: item, in: folder)
            XCTAssertEqual(form.fields.last?.value, "false")
            var draft = FormDraft(form: form)
            draft.set("true", for: "fills")
            _ = try await snippets.submit(edit, item: nil, draft: draft, page: page, timeout: 60)

            let filling = try await snippets.items(timeout: 60).items
            XCTAssertEqual(filling.first?.placeholder, "Name")
        }
    }

    func testASnippetWithGapsAsksForEachThenCopiesOrPastesTheText() async throws {
        let snippets = try shipped("Snippets")
        try await withPrivateHome { folder in
            try self.keep(#"[{"id":"1","title":"Reply","content":"Hi {name}, {Name}!\n{note} $& {date}","fills":true}]"#, of: "snippets", in: folder)
            let kept = try await snippets.items(timeout: 60).items
            let item = try XCTUnwrap(kept.first)
            XCTAssertEqual(item.after, .stay)

            for (button, save, target) in [("fill", "Copy", "clipboard"), ("fill-paste", "Paste", "pasted")] {
                let action = CommandAction(id: button, title: button)
                let (form, page) = try await self.pushedForm(action, of: snippets, item: item, input: "input.openspot.text=Ann\n", in: folder)
                XCTAssertEqual(form.fields.map(\.label), ["Name", "Note"])
                XCTAssertEqual(form.fields.map(\.value), ["Ann", nil])
                XCTAssertEqual(form.save, save)
                XCTAssertTrue(form.closes)
                var draft = FormDraft(form: form)
                draft.set("$1 ok", for: "gap-1")
                _ = try await snippets.submit(action, item: nil, draft: draft, page: page, timeout: 60)

                let text = try self.read(target, in: folder)
                XCTAssertTrue(text.hasPrefix("Hi Ann, Ann!\n$1 ok $& "), text)
                XCTAssertFalse(text.contains("{"), text)
            }
        }
    }

    func testTextHandedOverShowsOnlyTheSnippetsThatTakeIt() async throws {
        let snippets = try shipped("Snippets")
        try await withPrivateHome { folder in
            try self.keep(#"[{"id":"1","title":"Off","content":"{a}"},{"id":"2","title":"On","content":"[{a}] {clipboard}","fills":true}]"#, of: "snippets", in: folder)
            try "c".write(to: folder.appendingPathComponent("clipboard"), atomically: true, encoding: .utf8)

            let frame = try await Self.answer(of: snippets, "show", input: "input.text=hello\n")

            XCTAssertEqual(frame.items.map(\.title), ["On"])
            try await snippets.perform("fill", input: "input.openspot.item=2\ninput.text=hello\n", timeout: 60)
            XCTAssertEqual(try self.read("clipboard", in: folder), "[hello] c")
        }
    }

    func testANewSnippetOrAnEditWithNoNameIsNamedByItsFirstLine() async throws {
        let snippets = try shipped("Snippets")
        try await withPrivateHome { folder in
            let new = try await self.action("new", of: snippets)
            let (form, page) = try await self.pushedForm(new, of: snippets, item: nil, in: folder)
            var draft = FormDraft(form: form)
            draft.set("\n  Dear Ann,\nthanks", for: "content")
            _ = try await snippets.submit(new, item: nil, draft: draft, page: page, timeout: 60)

            let saved = try await snippets.items(timeout: 60).items
            let row = try XCTUnwrap(saved.first)
            XCTAssertEqual(row.title, "Dear Ann,")

            let edit = try await self.action("edit", of: snippets)
            let edited = try await self.pushedForm(edit, of: snippets, item: row, in: folder)
            var change = FormDraft(form: edited.form)
            change.set("", for: "title")
            change.set("See you", for: "content")
            _ = try await snippets.submit(edit, item: nil, draft: change, page: edited.page, timeout: 60)

            let changed = try await snippets.items(timeout: 60).items
            XCTAssertEqual(changed.map(\.title), ["See you"])
        }
    }

    func testSaveAsASnippetKeepsTheTextOfAChipNamedByItsFirstLine() async throws {
        let snippets = try shipped("Snippets")
        try await withPrivateHome { folder in
            XCTAssertEqual(try snippets.action("save").title, "Save as a snippet")

            try await snippets.perform("save", input: "input.text=  Dear Ann, thanks\n", timeout: 60)
            XCTAssertFalse(FileManager.default.fileExists(atPath: folder.appendingPathComponent("routes").path))

            let saved = try await snippets.items(timeout: 60).items
            XCTAssertEqual(saved.map(\.title), ["Dear Ann, thanks"])
            XCTAssertEqual(saved.map(\.subtitle), [" Dear Ann, thanks"])
        }
    }

    func testAPeekShowsTheWholeTextOfASnippet() async throws {
        let snippets = try shipped("Snippets")
        let text = "Say \"héllo\" \\ now\n\tthen $HOME\n" + String(repeating: "word ", count: 600)
        try await withPrivateHome { folder in
            try self.keep(Self.json([["id": "1", "title": "Hello", "content": text]]), of: "snippets", in: folder)

            let frame = try await snippets.items(timeout: 60)

            XCTAssertEqual(frame.errors, [])
            XCTAssertEqual(Peek(item: try XCTUnwrap(frame.items.first))?.look, .text(text))
        }
    }

    func testAMovedSnippetTakesItsNewPlace() async throws {
        let snippets = try shipped("Snippets")
        try await withPrivateHome { folder in
            try self.keep(Self.json(["A", "B", "C"].map { ["id": $0, "title": $0, "content": $0] }), of: "snippets", in: folder)
            let frame = try await snippets.items(timeout: 60)
            XCTAssertEqual(frame.reorderAction, "move")

            for (input, order) in [("item=A\ninput.openspot.after=C", ["B", "C", "A"]), ("item=A\ninput.openspot.before=C", ["B", "A", "C"]), ("item=A\ninput.openspot.before=gone", ["B", "A", "C"]), ("item=gone\ninput.openspot.before=A", ["B", "A", "C"])] {
                try await snippets.perform("move", input: "input.openspot.\(input)\n", timeout: 60)
                let moved = try await self.titles(of: snippets)
                XCTAssertEqual(moved, order, input)
            }
        }
    }

    private static func json(_ snippets: [[String: String]]) throws -> String {
        String(decoding: try JSONSerialization.data(withJSONObject: snippets), as: UTF8.self)
    }

    func testAnEditOrABlankSaveOfNoSnippetChangesNothing() async throws {
        let snippets = try shipped("Snippets")
        try await withPrivateHome { folder in
            try self.keep(Self.json([["id": "A", "title": "A", "content": "one"]]), of: "snippets", in: folder)

            try await snippets.perform("save", input: "input.text= \\n \n", timeout: 60)
            try await snippets.perform("edit", input: "input.openspot.item=gone\ninput.content=two\n", timeout: 60)

            let kept = try await self.titles(of: snippets)
            XCTAssertEqual(kept, ["A"])
        }
    }

    func testACopyOfAMissingSnippetFails() async throws {
        let snippets = try shipped("Snippets")
        try await withPrivateHome { _ in
            do {
                try await snippets.perform("press", input: "input.openspot.item=gone\n", timeout: 60)
                XCTFail("expected a failure")
            } catch let error as SpotError {
                XCTAssertEqual(error.reason, "This snippet is gone.")
            }
        }
    }
}
