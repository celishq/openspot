import XCTest
@testable import OpenspotCore

final class LinksSpotTests: RepoSpotsCase {
    func testLinksShowsTheIconThatOpenspotKeptForItsSite() async throws {
        let links = try shipped("Links")
        try await withPrivateHome { folder in
            try await self.savedLink("https://icons.test/deep/page", in: links)
            let items = try await links.items(timeout: 60).items
            let site = items.first { $0.title == "Site" }

            XCTAssertEqual(site?.image, folder.appendingPathComponent("link-cache/icons.test.png").path)
            XCTAssertEqual(site?.subtitle, "icons.test/deep/page")
        }
    }
    func testLinksKeepsItsGlyphWhenASiteHasNoIconAndAReadAsksTheWebNothing() async throws {
        let links = try shipped("Links")
        try await withPrivateHome { folder in
            try await self.savedLink("https://none.test", in: links)
            let before = try self.read("fetched", in: folder)
            let items = try await links.items(timeout: 60).items
            let site = items.first { $0.title == "Site" }
            try await self.readsEnded(of: links)

            XCTAssertNil(site?.image)
            XCTAssertEqual(site?.symbol, "link")
            XCTAssertEqual(before, "https://none.test\n")
            XCTAssertEqual(try self.read("fetched", in: folder), before)
        }
    }
    func testAReadStartsNoCatOrLsAndAsksTheWebNothing() async throws {
        let links = try shipped("Links")
        try await withPrivateHome { folder in
            let data = folder.appendingPathComponent("home/.config/openspot/data/links")
            try FileManager.default.createDirectory(at: data, withIntermediateDirectories: true)
            try #"[{"id":"1","title":"Site","url":"https://icons.test"}]"#.write(to: data.appendingPathComponent("links.json"), atomically: true, encoding: .utf8)
            for tool in ["cat", "ls"] {
                try "#!/bin/sh\necho \(tool) >> '\(folder.path)/started'\nexec /bin/\(tool) \"$@\"\n".writeScript(to: folder.appendingPathComponent("tools/\(tool)"))
            }

            let items = try await links.items(timeout: 60).items
            try await self.readsEnded(of: links)

            XCTAssertEqual(items.map(\.title), ["Site"])
            XCTAssertFalse(FileManager.default.fileExists(atPath: folder.appendingPathComponent("started").path))
            XCTAssertFalse(FileManager.default.fileExists(atPath: folder.appendingPathComponent("fetched").path))
        }
    }

    func testAnIconThatAnOlderLinksKeptStillShows() async throws {
        let links = try shipped("Links")
        try await withPrivateHome { folder in
            let data = folder.appendingPathComponent("home/.config/openspot/data/links")
            let icon = data.appendingPathComponent("icons/old.test.png")
            try FileManager.default.createDirectory(at: icon.deletingLastPathComponent(), withIntermediateDirectories: true)
            FileManager.default.createFile(atPath: icon.path, contents: Data("png".utf8))
            try #"[{"id":"1","title":"Old","url":"https://old.test/a"}]"#.write(to: data.appendingPathComponent("links.json"), atomically: true, encoding: .utf8)

            let items = try await links.items(timeout: 60).items

            XCTAssertEqual(items.first?.image, icon.path)
        }
    }
    func testASaveReadsOnlyTheLinkItSaved() async throws {
        let links = try shipped("Links")
        try await withPrivateHome { folder in
            let data = folder.appendingPathComponent("home/.config/openspot/data/links")
            try FileManager.default.createDirectory(at: data, withIntermediateDirectories: true)
            try #"[{"id":"1","title":"Other","url":"https://other.test"}]"#.write(to: data.appendingPathComponent("links.json"), atomically: true, encoding: .utf8)

            try await self.savedLink("https://icons.test", in: links)

            XCTAssertEqual(try self.read("fetched", in: folder), "https://icons.test\n")
        }
    }
    func testASaveReadsTheLinkInsideItsCall() async throws {
        let links = try shipped("Links")
        try await withPrivateHome { folder in
            FileManager.default.createFile(atPath: folder.appendingPathComponent("read-pause").path, contents: Data())

            try await self.savedLink("https://icons.test", in: links)

            XCTAssertTrue(FileManager.default.fileExists(atPath: folder.appendingPathComponent("link-cache/icons.test.png").path))
        }
    }
    func testAStopDuringTheReadEndsTheSave() async throws {
        let links = try shipped("Links")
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
        let links = try shipped("Links")
        try await withPrivateHome { folder in
            try await self.savedLink("https://unreachable.test/a", in: links)
            try await self.savedLink("https://unreachable.test/b", in: links)
            let items = try await links.items(timeout: 60).items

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
        let links = try shipped("Links")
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
        let links = try shipped("Links")
        try await withPrivateHome { folder in
            let new = try await self.action("new", of: links)
            XCTAssertEqual(new.placeholder, "Link to add")

            XCTAssertEqual((try? links.action("new"))?.textInput?.name, "url")
            XCTAssertFalse(try links.action("new").lacksInput)

            for input in ["", "input.url=example.com\n"] {
                let form = try await self.pushedForm(new, of: links, item: nil, input: input, in: folder).form
                XCTAssertEqual(form.title, "New link")
                XCTAssertEqual(form.fields.map(\.label), ["Link", "Name", "Description", "Folder"])
                XCTAssertEqual(form.fields.map { $0.required == true }, [true, false, false, false])
                XCTAssertEqual(FormDraft(form: form).values["url"] ?? "", input.isEmpty ? "" : "example.com")
            }
        }
    }

    func testLinksCompletesALinkAndOpensAndCopiesIt() async throws {
        let links = try shipped("Links")
        try await withPrivateHome { folder in
            let new = try await action("new", of: links)
            let (form, page) = try await self.pushedForm(new, of: links, item: nil, in: folder)
            var draft = FormDraft(form: form)
            draft.set("Docs", for: "title")
            draft.set(" github.com/a/b ", for: "url")
            _ = try await links.submit(new, item: nil, draft: draft, page: page, timeout: 60)

            let saved = try await links.items(timeout: 60).items
            let item = try XCTUnwrap(saved.first { $0.title == "Docs" })
            XCTAssertEqual(try self.read("routes", in: folder), "route push \(page) --title New link\nroute back\n")
            XCTAssertEqual(try self.read("selected", in: folder), item.run + "\n")
            XCTAssertEqual(item.subtitle, "github.com/a/b")
            XCTAssertEqual(item.hides, ["reveal"])

            try await links.perform("press", input: "input.openspot.item=\(item.run)\n", timeout: 60)
            XCTAssertEqual(try self.read("opened", in: folder), "https://github.com/a/b\n")

            try await links.perform("copy", input: "input.openspot.item=\(item.run)\n", timeout: 60)
            XCTAssertEqual(try self.read("clipboard", in: folder), "https://github.com/a/b")
            XCTAssertFalse(FileManager.default.fileExists(atPath: folder.appendingPathComponent("direct").path))
        }
    }

    func testANewLinkOrAnEditWithNoNameIsNamedByItsSite() async throws {
        let links = try shipped("Links")
        try await withPrivateHome { folder in
            let new = try await self.action("new", of: links)
            let (form, page) = try await self.pushedForm(new, of: links, item: nil, in: folder)
            var draft = FormDraft(form: form)
            draft.set("github.com/a/b", for: "url")
            _ = try await links.submit(new, item: nil, draft: draft, page: page, timeout: 60)

            let saved = try await links.items(timeout: 60).items
            let row = try XCTUnwrap(saved.last)
            XCTAssertEqual(row.title, "Github")

            let edit = try await self.action("edit", of: links)
            let edited = try await self.pushedForm(edit, of: links, item: row, in: folder)
            var change = FormDraft(form: edited.form)
            change.set("", for: "title")
            change.set("example.com", for: "url")
            _ = try await links.submit(edit, item: nil, draft: change, page: edited.page, timeout: 60)

            let changed = try await links.items(timeout: 60).items
            XCTAssertEqual(changed.last?.title, "Example")
        }
    }

    func testAddToLinksKeepsALinkUnderItsGivenNameOrItsSite() async throws {
        let links = try shipped("Links")
        try await withPrivateHome { folder in
            XCTAssertEqual(try links.action("add").title, "Add to Links")

            try await links.perform("add", input: "input.url=https://github.com/a/b\ninput.title=Docs\n", timeout: 60)
            try await links.perform("add", input: "input.url=https://example.com/c\n", timeout: 60)

            let saved = try await links.items(timeout: 60).items
            XCTAssertEqual(saved.suffix(2).map(\.title), ["Docs", "Example"])
            XCTAssertEqual(saved.suffix(2).map(\.subtitle), ["github.com/a/b", "example.com/c"])
            XCTAssertFalse(FileManager.default.fileExists(atPath: folder.appendingPathComponent("routes").path))
        }
    }

    private func added(_ url: String, title: String? = nil, site: String? = nil, description: String? = nil, to links: Spot) async throws -> SpotItem? {
        let said = [("title", title), ("site", site), ("description", description)].compactMap { key, value in value.map { "input.openspot.\(key)=\($0)\n" } }
        try await links.perform("add", input: "input.url=\(url)\n" + said.joined(), timeout: 60)
        return try await links.items(timeout: 60).items.last
    }

    func testATabIsNamedByItsServiceAndItsPage() async throws {
        let links = try shipped("Links")
        try await withPrivateHome { _ in
            let names: [(url: String, title: String, site: String?, name: String)] = [
                ("https://dashboard.stripe.com/refunds", "Refunds | Stripe", "Stripe", "Stripe: Refunds"),
                ("https://dash.cloudflare.com/", "Home", nil, "Cloudflare"),
                ("https://github.com/a/b", "a/b: A small tool · GitHub", "GitHub", "GitHub: a/b: A small tool"),
                ("https://stripe.com/docs", "Stripe Docs", "Stripe", "Stripe Docs"),
                ("https://news.bbc.co.uk/1", "BBC - Weather", nil, "Bbc: Weather"),
                ("http://localhost:3000/a", "Admin", nil, "localhost: Admin"),
                ("https://shop.test/x", "Oak desk — 120 cm", "Shop", "Shop: Oak desk — 120 cm")
            ]
            for name in names {
                let item = try await self.added(name.url, title: name.title, site: name.site, to: links)
                XCTAssertEqual(item?.title, name.name)
            }
        }
    }

    func testATabShowsItsDescriptionAndIsFoundByItsPlaceAndItsFirstTitle() async throws {
        let links = try shipped("Links")
        try await withPrivateHome { _ in
            let item = try await self.added("https://dash.cloudflare.com/dns?x=1", title: "Home", description: "Your domains and their records", to: links)

            XCTAssertEqual(item?.subtitle, "Your domains and their records")
            XCTAssertEqual(item?.keywords, ["dash.cloudflare.com/dns", "Cloudflare", "Home"])
        }
    }

    func testAPageGivesTheNameAndTheDescriptionThatTheTabLacks() async throws {
        let links = try shipped("Links")
        try await withPrivateHome { _ in
            let item = try await self.added("https://pages.test/a", to: links)

            XCTAssertEqual(item?.title, "Pages")
            XCTAssertEqual(item?.subtitle, "Keeps every page you write")
        }
    }

    func testAPageThatAsksToSignInGivesOnlyItsService() async throws {
        let links = try shipped("Links")
        try await withPrivateHome { _ in
            let item = try await self.added("https://private.test/bills", title: "Bills", to: links)

            XCTAssertEqual(item?.title, "Private: Bills")
            XCTAssertEqual(item?.subtitle, "private.test/bills")
        }
    }

    func testTheSamePageIsKeptOnceUnderTheNameThePersonGave() async throws {
        let links = try shipped("Links")
        try await withPrivateHome { folder in
            try await links.perform("add", input: "input.url=https://www.site.test/a/\ninput.title=Mine\n", timeout: 60)
            let item = try await self.added("http://site.test/a", title: "Other", description: "What it is", to: links)
            _ = try await self.added("https://site.test/a?b=1", title: "Another", to: links)
            let all = try await links.items(timeout: 60).items
            let selected = try self.read("selected", in: folder).split(separator: "\n")

            XCTAssertEqual(item?.title, "Mine")
            XCTAssertEqual(item?.subtitle, "What it is")
            XCTAssertEqual(all.map(\.title), ["Downloads", "Documents", "Mine", "Site: Another"])
            XCTAssertEqual(selected[0], selected[1])
        }
    }

    private static let exported = """
        <!DOCTYPE NETSCAPE-Bookmark-file-1>
        <H1>Bookmarks</H1>
        \t<DT><H3 FOLDED>Favorites</H3>
        \t<DL><p>
        \t\t<DT><A HREF="https://dash.cloudflare.com/">Home</A>
        \t\t<DT><H3 FOLDED>Work &amp; Pay</H3>
        \t\t<DL><p>
        \t\t\t<DT><A HREF="https://dashboard.stripe.com/refunds?a=1&amp;b=2">Refunds | Stripe</A>
        \t\t\t<DT><A HREF="https://pages.test/a">Home</A>
        \t\t\t<DT><A HREF="javascript:void(0)">Script</A>
        \t\t</DL><p>
        \t</DL><p>
        \t<DT><H3 FOLDED id="com.apple.ReadingList">Reading List</H3>
        \t<DL><p>
        \t\t<DT><A HREF="https://later.test/">Later</A>
        \t</DL><p>
        \t<DT><A HREF="https://dash.cloudflare.com">Again</A>
        \t<DT><A HREF="https://loose.test/">Loose</A>
        """

    func testAnExportOfABrowserComesInWithItsFoldersAndEachPageOnce() async throws {
        let links = try shipped("Links")
        try await withPrivateHome { folder in
            let file = folder.appendingPathComponent("Bookmarks.html")
            try Self.exported.write(to: file, atomically: true, encoding: .utf8)

            try await links.perform("import", input: "input.files=\(file.path)\n", timeout: 60)
            try await self.wait("the pages") { ((try? self.read("fetched", in: folder)) ?? "").split(separator: "\n").count == 4 }
            var items = try await links.items(timeout: 60).items
            for _ in 0..<100 where !items.contains(where: { $0.subtitle == "Keeps every page you write" }) { items = try await links.items(timeout: 60).items }

            XCTAssertEqual(items.map(\.title), ["Downloads", "Documents", "Loose", "Cloudflare", "Stripe: Refunds", "Pages"])
            XCTAssertEqual(items.map(\.section), [nil, nil, nil, "Favorites", "Work & Pay", "Work & Pay"])
            XCTAssertEqual(items.last?.subtitle, "Keeps every page you write")
            XCTAssertTrue(items.last?.keywords.contains("Work & Pay") == true)

            try await links.perform("import", input: "input.files=\(file.path)\n", timeout: 60)
            let again = try await links.items(timeout: 60).items
            XCTAssertEqual(again.count, items.count)
            XCTAssertEqual(try self.read("toasts", in: folder), "Added 4 links to Links.\nLinks already has all of these bookmarks.\n")
        }
    }

    func testTheOrderFollowsTheSettingAndFoldersShowOnlyInYourOwn() async throws {
        let links = try shipped("Links")
        try await withPrivateHome { folder in
            let data = folder.appendingPathComponent("home/.config/openspot/data/links")
            try FileManager.default.createDirectory(at: data, withIntermediateDirectories: true)
            try #"[{"id":"1","title":"Old","url":"~/Old"},{"id":"2","title":"Mid","url":"~/Mid","folder":"Work","added":10,"used":90},{"id":"3","title":"New","url":"~/New","added":20}]"#.write(to: data.appendingPathComponent("links.json"), atomically: true, encoding: .utf8)
            for name in ["Old", "New"] { try FileManager.default.createDirectory(at: folder.appendingPathComponent("home/\(name)"), withIntermediateDirectories: true) }

            let own = try await self.titles(of: links, order: "Your order")
            let added = try await self.titles(of: links, order: "Recently added")
            let used = try await self.titles(of: links, order: "Recently used")
            try await links.perform("press", input: "input.openspot.item=3\n", timeout: 60)
            let after = try await self.titles(of: links, order: "Recently used")

            XCTAssertEqual(own.map(\.title), ["Old", "New", "Mid"])
            XCTAssertEqual(own.map(\.section), [nil, nil, "Work"])
            XCTAssertEqual(added.map(\.title), ["New", "Mid", "Old"])
            XCTAssertEqual(added.map(\.section), [nil, nil, nil])
            XCTAssertEqual(used.map(\.title), ["Mid", "Old", "New"])
            XCTAssertEqual(after.map(\.title), ["New", "Mid", "Old"])
        }
    }

    private func titles(of links: Spot, order: String) async throws -> [SpotItem] {
        try await TestSettings.with(["order": order]) { try await links.items(timeout: 60).items }
    }

    func testAMovedLinkTakesItsNewPlaceAndTheFolderItLandsIn() async throws {
        let links = try shipped("Links")
        try await withPrivateHome { folder in
            let data = folder.appendingPathComponent("home/.config/openspot/data/links")
            try FileManager.default.createDirectory(at: data, withIntermediateDirectories: true)
            try #"[{"id":"1","title":"One","url":"~/1","folder":"Work"},{"id":"2","title":"Two","url":"~/2","folder":"Home"},{"id":"3","title":"Three","url":"~/3","folder":"Work"}]"#.write(to: data.appendingPathComponent("links.json"), atomically: true, encoding: .utf8)

            try await links.perform("move", input: "input.openspot.item=1\ninput.openspot.before=2\n", timeout: 60)
            let crossed = try await self.titles(of: links, order: "Your order")
            try await links.perform("move", input: "input.openspot.item=1\ninput.openspot.after=2\n", timeout: 60)
            let passed = try await self.titles(of: links, order: "Your order")

            XCTAssertEqual(crossed.map(\.title), ["Three", "One", "Two"])
            XCTAssertEqual(crossed.map(\.section), ["Work", "Home", "Home"])
            XCTAssertEqual(passed.map(\.title), ["Three", "Two", "One"])
        }
    }

    func testAnImportOfAFileWithNoBookmarksSaysSo() async throws {
        let links = try shipped("Links")
        try await withPrivateHome { folder in
            let file = folder.appendingPathComponent("page.html")
            try "<p>Hello".write(to: file, atomically: true, encoding: .utf8)
            do {
                try await links.perform("import", input: "input.files=\(file.path)\n", timeout: 60)
                XCTFail("expected a failure")
            } catch let error as SpotError {
                XCTAssertEqual(error.reason, "Openspot found no bookmarks in this file. Export them from your browser again.")
            }
        }
    }

    func testLinksRefusesALinkWithSpaces() async throws {
        let links = try shipped("Links")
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
        let links = try shipped("Links")
        try await withPrivateHome { folder in
            let frame = try await links.items(timeout: 60)
            let items = frame.items

            XCTAssertTrue(frame.hotkeys)

            XCTAssertEqual(items.map(\.title), ["Downloads", "Documents"])
            XCTAssertEqual(items.first?.subtitle, "~/Downloads")
            XCTAssertEqual(items.first?.iconFile, folder.path + "/home/Downloads")
            XCTAssertNil(items.first?.hides)
        }
    }

    func testTwoQuickDeletesBothLand() async throws {
        let links = try shipped("Links")
        try await withPrivateHome { folder in
            let delete = try await self.action("delete", of: links)
            let items = try await links.items(timeout: 60).items
            try Self.slowChanges(in: folder)

            async let first: Void = links.perform(delete.id, input: "input.openspot.item=\(items[0].run)\n", timeout: 60)
            async let second: Void = links.perform(delete.id, input: "input.openspot.item=\(items[1].run)\n", timeout: 60)
            _ = try await (first, second)

            let left = try await links.items(timeout: 60).items
            XCTAssertEqual(left.map(\.title), [])
        }
    }

    func testANewLinkAndAnEditAtOnceBothLand() async throws {
        let links = try shipped("Links")
        try await withPrivateHome { folder in
            _ = try await links.items(timeout: 60)
            try Self.slowChanges(in: folder)

            async let first: Void = links.perform("new", input: "input.title=Site\ninput.url=~/Site\n", timeout: 60)
            async let second: Void = links.perform("edit", input: "input.openspot.item=downloads\ninput.title=Loads\ninput.url=~/Downloads\n", timeout: 60)
            _ = try await (first, second)

            let kept = try await links.items(timeout: 60).items
            XCTAssertEqual(kept.map(\.title), ["Loads", "Documents", "Site"])
        }
    }

    func testAChangeThatFailsLeavesTheLinksAsTheyWere() async throws {
        let links = try shipped("Links")
        try await withPrivateHome { folder in
            _ = try await links.items(timeout: 60)
            try "#!/bin/sh\ncase \"$*\" in -c*/links.json) echo 'jq: broken' >&2; exit 5 ;; esac\nexec /usr/bin/jq \"$@\"\n".writeScript(to: folder.appendingPathComponent("tools/jq"))

            for (word, input) in [("new", "input.title=Site\ninput.url=~/Site\n"), ("add", "input.url=~/Site\n"), ("edit", "input.openspot.item=downloads\ninput.title=B\ninput.url=~/B\n"), ("delete", "input.openspot.item=downloads\n")] {
                do {
                    try await links.perform(word, input: input, timeout: 60)
                    XCTFail("\(word) did not fail")
                } catch let error as SpotError {
                    XCTAssertEqual(error.reason, "Openspot couldn't change your links, so the list is as it was.", word)
                }
            }

            let left = try await links.items(timeout: 60).items
            XCTAssertEqual(left.map(\.title), ["Downloads", "Documents"])
        }
    }

    func testLinksOpensAFolderAndKeepsSpacesInItsPath() async throws {
        let links = try shipped("Links")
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
            let all = try await links.items(timeout: 60).items
            let item = try XCTUnwrap(all.first { $0.run == run })

            try await links.perform("press", input: "input.openspot.item=\(item.run)\n", timeout: 60)

            XCTAssertEqual(item.iconFile, place.path)
            XCTAssertEqual(try self.read("file-open", in: folder), place.path + "\n")
        }
    }

    func testLinksSaysWhenAFolderIsGone() async throws {
        let links = try shipped("Links")
        try await withPrivateHome { folder in
            let downloads = try await links.items(timeout: 60).items.first { $0.title == "Downloads" }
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
        let links = try shipped("Links")
        try await withPrivateHome { folder in
            try FileManager.default.createDirectory(at: folder.appendingPathComponent("home/Downloads"), withIntermediateDirectories: true)
            let items = try await links.items(timeout: 60).items
            let downloads = try XCTUnwrap(items.first { $0.title == "Downloads" })

            try await links.perform("reveal", input: "input.openspot.item=\(downloads.run)\n", timeout: 60)

            XCTAssertEqual(try self.read("file-open", in: folder), "--reveal \(folder.path)/home/Downloads\n")
        }
    }
}
