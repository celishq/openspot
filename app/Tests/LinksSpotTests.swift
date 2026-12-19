import XCTest
@testable import OpenspotCore

final class LinksSpotTests: RepoSpotsCase {
    private static func saved(in links: Spot) async throws -> [SpotItem] {
        try await links.items(timeout: 60).items.filter { $0.run != "new-link" }
    }

    func testLinksShowsTheIconThatOpenspotKeptForItsSite() async throws {
        let links = try XCTUnwrap(try scan.spots.first { $0.name == "Links" })
        try await withPrivateHome { folder in
            try await self.savedLink("https://icons.test/deep/page", in: links)
            let items = try await Self.saved(in: links)
            let site = items.first { $0.title == "Site" }

            XCTAssertEqual(site?.image, folder.appendingPathComponent("link-cache/icons.test.png").path)
            XCTAssertEqual(site?.subtitle, "icons.test")
        }
    }
    func testLinksKeepsItsGlyphWhenASiteHasNoIconAndAReadAsksTheWebNothing() async throws {
        let links = try XCTUnwrap(try scan.spots.first { $0.name == "Links" })
        try await withPrivateHome { folder in
            try await self.savedLink("https://none.test", in: links)
            let before = try self.read("fetched", in: folder)
            let items = try await Self.saved(in: links)
            let site = items.first { $0.title == "Site" }
            try await self.readsEnded(of: links)

            XCTAssertNil(site?.image)
            XCTAssertEqual(site?.symbol, "link")
            XCTAssertEqual(before, "https://none.test\n")
            XCTAssertEqual(try self.read("fetched", in: folder), before)
        }
    }
    func testAReadStartsNoCatOrLsAndAsksTheWebNothing() async throws {
        let links = try XCTUnwrap(try scan.spots.first { $0.name == "Links" })
        try await withPrivateHome { folder in
            let data = folder.appendingPathComponent("home/.config/openspot/data/links")
            try FileManager.default.createDirectory(at: data, withIntermediateDirectories: true)
            try #"[{"id":"1","title":"Site","url":"https://icons.test"}]"#.write(to: data.appendingPathComponent("links.json"), atomically: true, encoding: .utf8)
            for tool in ["cat", "ls"] {
                try "#!/bin/sh\necho \(tool) >> '\(folder.path)/started'\nexec /bin/\(tool) \"$@\"\n".writeScript(to: folder.appendingPathComponent("tools/\(tool)"))
            }

            let items = try await Self.saved(in: links)
            try await self.readsEnded(of: links)

            XCTAssertEqual(items.map(\.title), ["Site"])
            XCTAssertFalse(FileManager.default.fileExists(atPath: folder.appendingPathComponent("started").path))
            XCTAssertFalse(FileManager.default.fileExists(atPath: folder.appendingPathComponent("fetched").path))
        }
    }

    func testAnIconThatAnOlderLinksKeptStillShows() async throws {
        let links = try XCTUnwrap(try scan.spots.first { $0.name == "Links" })
        try await withPrivateHome { folder in
            let data = folder.appendingPathComponent("home/.config/openspot/data/links")
            let icon = data.appendingPathComponent("icons/old.test.png")
            try FileManager.default.createDirectory(at: icon.deletingLastPathComponent(), withIntermediateDirectories: true)
            FileManager.default.createFile(atPath: icon.path, contents: Data("png".utf8))
            try #"[{"id":"1","title":"Old","url":"https://old.test/a"}]"#.write(to: data.appendingPathComponent("links.json"), atomically: true, encoding: .utf8)

            let items = try await Self.saved(in: links)

            XCTAssertEqual(items.first?.image, icon.path)
        }
    }
    func testASaveReadsOnlyTheLinkItSaved() async throws {
        let links = try XCTUnwrap(try scan.spots.first { $0.name == "Links" })
        try await withPrivateHome { folder in
            let data = folder.appendingPathComponent("home/.config/openspot/data/links")
            try FileManager.default.createDirectory(at: data, withIntermediateDirectories: true)
            try #"[{"id":"1","title":"Other","url":"https://other.test"}]"#.write(to: data.appendingPathComponent("links.json"), atomically: true, encoding: .utf8)

            try await self.savedLink("https://icons.test", in: links)

            XCTAssertEqual(try self.read("fetched", in: folder), "https://icons.test\n")
        }
    }
    func testASaveReadsTheLinkInsideItsCall() async throws {
        let links = try XCTUnwrap(try scan.spots.first { $0.name == "Links" })
        try await withPrivateHome { folder in
            FileManager.default.createFile(atPath: folder.appendingPathComponent("read-pause").path, contents: Data())

            try await self.savedLink("https://icons.test", in: links)

            XCTAssertTrue(FileManager.default.fileExists(atPath: folder.appendingPathComponent("link-cache/icons.test.png").path))
        }
    }
    func testAStopDuringTheReadEndsTheSave() async throws {
        let links = try XCTUnwrap(try scan.spots.first { $0.name == "Links" })
        try await withPrivateHome { folder in
            let save = ScriptProcess(url: links.url, arguments: ["new"], mode: .once(input: "input.title=Slow\ninput.url=https://slow.test\n"), stopPause: 0.5, dataName: links.dataName, base: TestEnvironment.values)
            let frames = save.start()

            try await self.wait("the read") { FileManager.default.fileExists(atPath: folder.appendingPathComponent("read.pid").path) }
            save.stop()
            for try await _ in frames {}

            try await self.wait("the end of the save") { !save.isRunning }
        }
    }
    func testALinkThatCannotBeReachedIsSavedAndReadAgainAtTheNextSave() async throws {
        let links = try XCTUnwrap(try scan.spots.first { $0.name == "Links" })
        try await withPrivateHome { folder in
            try await self.savedLink("https://unreachable.test/a", in: links)
            try await self.savedLink("https://unreachable.test/b", in: links)
            let items = try await Self.saved(in: links)

            XCTAssertEqual(try self.read("fetched", in: folder), "https://unreachable.test/a\nhttps://unreachable.test/b\n")
            XCTAssertEqual(items.suffix(2).map(\.symbol), ["link", "link"])
        }
    }
    private func readsEnded(of spot: Spot) async throws {
        try await wait("the end of each read of \(spot.name)", seconds: 60) {
            let pgrep = Process()
            pgrep.executableURL = URL(fileURLWithPath: "/usr/bin/pgrep")
            pgrep.arguments = ["-f", "\(spot.url.path) read"]
            pgrep.standardOutput = FileHandle.nullDevice
            guard (try? pgrep.run()) != nil else { return false }
            pgrep.waitUntilExit()
            return pgrep.terminationStatus != 0
        }
    }

    func testAnEditReadsItsNewLink() async throws {
        let links = try XCTUnwrap(try scan.spots.first { $0.name == "Links" })
        try await withPrivateHome { folder in
            let edit = try await action("edit", of: links)
            let data = folder.appendingPathComponent("home/.config/openspot/data/links")
            try #"[{"id":"1","title":"Site","url":"https://none.test"}]"#.write(to: data.appendingPathComponent("links.json"), atomically: true, encoding: .utf8)
            let row = SpotItem(title: "Site", run: "1")
            let (form, page) = try await self.pushedForm(edit, of: links, item: row, in: folder)
            var draft = FormDraft(form: form)
            draft.set("https://icons.test", for: "url")

            _ = try await links.submit(edit, item: nil, draft: draft, page: page, timeout: 60)

            XCTAssertEqual(form.title, "Edit link")
            XCTAssertEqual(try self.read("routes", in: folder), "route push \(page) --title Edit link\nroute back\n")
            XCTAssertEqual(try self.read("selected", in: folder), "1\n")
            XCTAssertEqual(try self.read("fetched", in: folder), "https://icons.test\n")
        }
    }

    func testNewTakesTheTextOfASlashCommandAsItsLink() async throws {
        let links = try XCTUnwrap(try scan.spots.first { $0.name == "Links" })
        try await withPrivateHome { folder in
            let new = try await self.action("new", of: links)
            XCTAssertEqual(new.placeholder, "Link to add")

            XCTAssertEqual((try? links.action("new"))?.textInput?.name, "url")
            XCTAssertFalse(try links.action("new").lacksInput)

            for input in ["", "input.url=example.com\n"] {
                let form = try await self.pushedForm(new, of: links, item: nil, input: input, in: folder).form
                XCTAssertEqual(form.title, "New link")
                XCTAssertEqual(form.fields.map(\.label), ["Link", "Name"])
                XCTAssertEqual(form.fields.map { $0.required == true }, [true, false])
                XCTAssertEqual(FormDraft(form: form).values["url"] ?? "", input.isEmpty ? "" : "example.com")
            }
        }
    }

    func testLinksCompletesALinkAndOpensAndCopiesIt() async throws {
        let links = try XCTUnwrap(try scan.spots.first { $0.name == "Links" })
        try await withPrivateHome { folder in
            let new = try await action("new", of: links)
            let (form, page) = try await self.pushedForm(new, of: links, item: nil, in: folder)
            var draft = FormDraft(form: form)
            draft.set("Docs", for: "title")
            draft.set(" github.com/a/b ", for: "url")
            _ = try await links.submit(new, item: nil, draft: draft, page: page, timeout: 60)

            let saved = try await Self.saved(in: links)
            let item = try XCTUnwrap(saved.first { $0.title == "Docs" })
            XCTAssertEqual(try self.read("routes", in: folder), "route push \(page) --title New link\nroute back\n")
            XCTAssertEqual(try self.read("selected", in: folder), item.run + "\n")
            XCTAssertEqual(item.subtitle, "github.com")
            XCTAssertEqual(item.hides, ["reveal"])

            try await links.perform("press", input: "input.openspot.item=\(item.run)\n", timeout: 60)
            XCTAssertEqual(try self.read("opened", in: folder), "https://github.com/a/b\n")

            try await links.perform("copy", input: "input.openspot.item=\(item.run)\n", timeout: 60)
            XCTAssertEqual(try self.read("clipboard", in: folder), "https://github.com/a/b")
            XCTAssertFalse(FileManager.default.fileExists(atPath: folder.appendingPathComponent("direct").path))
        }
    }

    func testANewLinkOrAnEditWithNoNameIsNamedByItsLink() async throws {
        let links = try XCTUnwrap(try scan.spots.first { $0.name == "Links" })
        try await withPrivateHome { folder in
            let new = try await self.action("new", of: links)
            let (form, page) = try await self.pushedForm(new, of: links, item: nil, in: folder)
            var draft = FormDraft(form: form)
            draft.set("github.com/a/b", for: "url")
            _ = try await links.submit(new, item: nil, draft: draft, page: page, timeout: 60)

            let saved = try await Self.saved(in: links)
            let row = try XCTUnwrap(saved.last)
            XCTAssertEqual(row.title, "https://github.com/a/b")

            let edit = try await self.action("edit", of: links)
            let edited = try await self.pushedForm(edit, of: links, item: row, in: folder)
            var change = FormDraft(form: edited.form)
            change.set("", for: "title")
            change.set("example.com", for: "url")
            _ = try await links.submit(edit, item: nil, draft: change, page: edited.page, timeout: 60)

            let changed = try await Self.saved(in: links)
            XCTAssertEqual(changed.last?.title, "https://example.com")
        }
    }

    func testAddToLinksKeepsTheLinkOfAChipUnderItsTitleOrItsLink() async throws {
        let links = try XCTUnwrap(try scan.spots.first { $0.name == "Links" })
        try await withPrivateHome { folder in
            XCTAssertEqual(try links.action("add").title, "Add to Links")

            try await links.perform("add", input: "input.url=https://github.com/a/b\ninput.title=Docs\n", timeout: 60)
            try await links.perform("add", input: "input.url=https://example.com/c\n", timeout: 60)

            let saved = try await Self.saved(in: links)
            XCTAssertEqual(saved.suffix(2).map(\.title), ["Docs", "https://example.com/c"])
            XCTAssertEqual(saved.suffix(2).map(\.subtitle), ["github.com", "example.com"])
            XCTAssertFalse(FileManager.default.fileExists(atPath: folder.appendingPathComponent("routes").path))
        }
    }

    func testLinksRefusesALinkWithSpaces() async throws {
        let links = try XCTUnwrap(try scan.spots.first { $0.name == "Links" })
        try await withPrivateHome { folder in
            let new = try await action("new", of: links)
            let (form, page) = try await self.pushedForm(new, of: links, item: nil, in: folder)
            var draft = FormDraft(form: form)
            draft.set("Bad", for: "title")
            draft.set("not a link", for: "url")
            do {
                _ = try await links.submit(new, item: nil, draft: draft, page: page, timeout: 60)
                XCTFail("expected a failure")
            } catch let error as SpotError {
                XCTAssertEqual(error.reason, "Enter a link with no spaces, or a path.")
            }
        }
    }

    func testLinksStartWithTheFolderShortcuts() async throws {
        let links = try XCTUnwrap(try scan.spots.first { $0.name == "Links" })
        try await withPrivateHome { folder in
            let frame = try await links.items(timeout: 60)
            let items = frame.items

            XCTAssertTrue(frame.hotkeys)

            XCTAssertEqual(items.map(\.title), ["Downloads", "Documents", "New link…"])
            XCTAssertEqual(items.last?.fields.first { $0.key == "action" }?.value, "route push new:{}")
            XCTAssertEqual(items.first?.subtitle, "~/Downloads")
            XCTAssertEqual(items.first?.iconFile, folder.path + "/home/Downloads")
            XCTAssertNil(items.first?.hides)
        }
    }

    func testTwoQuickDeletesBothLand() async throws {
        let links = try XCTUnwrap(try scan.spots.first { $0.name == "Links" })
        try await withPrivateHome { folder in
            let delete = try await self.action("delete", of: links)
            let items = try await Self.saved(in: links)
            try """
            #!/bin/sh
            case "$*" in
              *'.id != $id'*)
                input=$(cat)
                touch '\(folder.path)/deleting.'$$
                n=0
                while [ "$(ls '\(folder.path)' | grep -c '^deleting\\.')" -lt 2 ] && [ $n -lt 50 ]; do sleep 0.02; n=$((n + 1)); done
                printf '%s' "$input" | /usr/bin/jq "$@"
                ;;
              *) exec /usr/bin/jq "$@" ;;
            esac

            """.writeScript(to: folder.appendingPathComponent("tools/jq"))

            async let first: Void = links.perform(delete.id, input: "input.openspot.item=\(items[0].run)\n", timeout: 60)
            async let second: Void = links.perform(delete.id, input: "input.openspot.item=\(items[1].run)\n", timeout: 60)
            _ = try await (first, second)

            let left = try await Self.saved(in: links)
            XCTAssertEqual(left.map(\.title), [])
        }
    }

    func testLinksOpensAFolderAndKeepsSpacesInItsPath() async throws {
        let links = try XCTUnwrap(try scan.spots.first { $0.name == "Links" })
        try await withPrivateHome { folder in
            let place = folder.appendingPathComponent("home/My Work")
            try FileManager.default.createDirectory(at: place, withIntermediateDirectories: true)
            let new = try await self.action("new", of: links)
            let (form, page) = try await self.pushedForm(new, of: links, item: nil, in: folder)
            var draft = FormDraft(form: form)
            draft.set("Work", for: "title")
            draft.set("~/My Work", for: "url")
            _ = try await links.submit(new, item: nil, draft: draft, page: page, timeout: 60)
            let run = try self.read("selected", in: folder).trimmingCharacters(in: .newlines)
            let all = try await Self.saved(in: links)
            let item = try XCTUnwrap(all.first { $0.run == run })

            try await links.perform("press", input: "input.openspot.item=\(item.run)\n", timeout: 60)

            XCTAssertEqual(item.iconFile, place.path)
            XCTAssertEqual(try self.read("opened", in: folder), place.path + "\n")
        }
    }

    func testLinksSaysWhenAFolderIsGone() async throws {
        let links = try XCTUnwrap(try scan.spots.first { $0.name == "Links" })
        try await withPrivateHome { folder in
            let downloads = try await Self.saved(in: links).first { $0.title == "Downloads" }
            do {
                let item = try XCTUnwrap(downloads)
                try await links.perform("press", input: "input.openspot.item=\(item.run)\n", timeout: 60)
                XCTFail("expected a failure")
            } catch let error as SpotError {
                XCTAssertEqual(error.reason, "Openspot cannot find \(folder.path)/home/Downloads.")
            }
        }
    }

    func testLinksShowsAFolderInFinder() async throws {
        let links = try XCTUnwrap(try scan.spots.first { $0.name == "Links" })
        try await withPrivateHome { folder in
            try FileManager.default.createDirectory(at: folder.appendingPathComponent("home/Downloads"), withIntermediateDirectories: true)
            let items = try await Self.saved(in: links)
            let downloads = try XCTUnwrap(items.first { $0.title == "Downloads" })

            try await links.perform("reveal", input: "input.openspot.item=\(downloads.run)\n", timeout: 60)

            XCTAssertEqual(try self.read("opened", in: folder), "-R\n")
        }
    }
}
