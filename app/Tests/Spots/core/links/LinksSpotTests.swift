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

            XCTAssertNil(site?.image)
            XCTAssertEqual(site?.symbol, "link")
            XCTAssertEqual(before, "https://none.test\n")
            XCTAssertEqual(try self.read("fetched", in: folder), before)
        }
    }
    func testASaveReadsOnlyTheLinkItSaved() async throws {
        let links = try shipped("Links")
        try await withPrivateHome { folder in
            try self.keep(#"[{"id":"1","title":"Other","url":"https://other.test"}]"#, of: "links", in: folder)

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
    func testAnEditReadsItsNewLink() async throws {
        let links = try shipped("Links")
        try await withPrivateHome { folder in
            let edit = try await action("edit", of: links)
            try self.keep(#"[{"id":"1","title":"Site","url":"https://none.test"}]"#, of: "links", in: folder)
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

    private func gapLink(_ url: String, in links: Spot, folder: URL) async throws -> SpotItem {
        let list = [["id": "1", "title": "Site", "url": url]]
        try keep(String(decoding: try JSONSerialization.data(withJSONObject: list), as: UTF8.self), of: "links", in: folder)
        let items = try await links.items(timeout: 60).items
        return try XCTUnwrap(items.first)
    }

    private func fill(_ button: String, _ values: [String], of item: SpotItem, in links: Spot, folder: URL) async throws -> ItemForm {
        let action = CommandAction(id: button, title: button)
        let (form, page) = try await pushedForm(action, of: links, item: item, in: folder)
        var draft = FormDraft(form: form)
        for (index, value) in values.enumerated() { draft.set(value, for: "gap-\(index)") }
        _ = try await links.submit(action, item: nil, draft: draft, page: page, timeout: 60)
        return form
    }

    func testALinkWithGapsAsksForEachOnceThenOpensWithEachValueEncoded() async throws {
        let links = try shipped("Links")
        try await withPrivateHome { folder in
            let item = try await self.gapLink("https://github.com/{repo}/issues?q={Query}&again={query}", in: links, folder: folder)
            XCTAssertEqual(item.placeholder, "Repo")
            XCTAssertEqual(item.after, .done)
            XCTAssertEqual(item.act?.word, "fill")

            let form = try await self.fill("fill", ["a/b", "x & y/z"], of: item, in: links, folder: folder)

            XCTAssertEqual(form.fields.map(\.label), ["Repo", "Query"])
            XCTAssertEqual(form.save, "Open")
            XCTAssertTrue(form.closes)
            XCTAssertEqual(try self.read("opened", in: folder), "https://github.com/a/b/issues?q=x%20%26%20y%2Fz&again=x%20%26%20y%2Fz\n")
        }
    }

    func testTypedTextFillsTheFirstGapAndTheFormAsksForTheRest() async throws {
        let links = try shipped("Links")
        try await withPrivateHome { folder in
            var item = try await self.gapLink("https://a.test/?q={query}", in: links, folder: folder)
            try await links.perform("fill", input: "input.openspot.item=1\ninput.openspot.text=open spot\n", timeout: 60)
            XCTAssertEqual(try self.read("opened", in: folder), "https://a.test/?q=open%20spot\n")
            XCTAssertFalse(FileManager.default.fileExists(atPath: folder.appendingPathComponent("routes").path))

            item = try await self.gapLink("https://a.test/{one}/{two}", in: links, folder: folder)
            let form = try await self.pushedForm(CommandAction(id: "fill", title: ""), of: links, item: item, input: "input.openspot.text=first\n", in: folder).form
            XCTAssertEqual(form.fields.map(\.value), ["first", nil])
        }
    }

    func testADateAndTheClipboardFillThemselves() async throws {
        let links = try shipped("Links")
        try await withPrivateHome { folder in
            let item = try await self.gapLink("https://a.test/{date}?q={clipboard}", in: links, folder: folder)
            XCTAssertNil(item.placeholder)
            XCTAssertEqual(item.after, .close)
            try "".write(to: folder.appendingPathComponent("clipboard"), atomically: true, encoding: .utf8)
            do {
                try await links.perform("fill", input: "input.openspot.item=1\n", timeout: 60)
                XCTFail("an empty clipboard filled a gap")
            } catch let error as SpotError {
                XCTAssertEqual(error.reason, "Copy some text first, since this link takes it from the clipboard.")
            }
            try "a b".write(to: folder.appendingPathComponent("clipboard"), atomically: true, encoding: .utf8)

            try await links.perform("fill", input: "input.openspot.item=1\n", timeout: 60)

            let opened = try self.read("opened", in: folder)
            XCTAssertNotNil(opened.range(of: #"^https://a\.test/\d{4}-\d\d-\d\d\?q=a%20b\n$"#, options: .regularExpression), opened)
        }
    }

    func testAGapInTheSiteTakesAPortOrAWholeAddress() async throws {
        let links = try shipped("Links")
        try await withPrivateHome { folder in
            for (url, text, opened) in [("http://{host}/admin", "localhost:3000", "http://localhost:3000/admin"), ("https://{page}", "https://a.test/b?c=d", "https://a.test/b?c=d")] {
                _ = try await self.gapLink(url, in: links, folder: folder)
                try await links.perform("fill", input: "input.openspot.item=1\ninput.openspot.text=\(text)\n", timeout: 60)
                XCTAssertEqual(try self.read("opened", in: folder), opened + "\n")
            }
        }
    }

    func testCopyFillsTheGapsToo() async throws {
        let links = try shipped("Links")
        try await withPrivateHome { folder in
            let item = try await self.gapLink("~/Projects/{name}", in: links, folder: folder)
            XCTAssertEqual(item.hides, ["reveal", "ask"])

            let form = try await self.fill("copy", ["my app"], of: item, in: links, folder: folder)

            XCTAssertEqual(form.save, "Copy")
            XCTAssertEqual(try self.read("clipboard", in: folder), "~/Projects/my app")
        }
    }

    func testANewLinkWithGapsIsNamedByItsSiteAndReadsOnlyTheSite() async throws {
        let links = try shipped("Links")
        try await withPrivateHome { folder in
            try await links.perform("add", input: "input.url=pages.test/find?q={my query}\n", timeout: 60)
            try await links.perform("add", input: "input.url=https://{team}.slack.com/x\n", timeout: 60)

            let saved = try await links.items(timeout: 60).items.suffix(2)
            XCTAssertEqual(saved.map(\.title), ["Pages", "Slack"])
            XCTAssertEqual(saved.map(\.subtitle), ["pages.test/find?q={my query}", "{team}.slack.com/x"])
            XCTAssertEqual(try self.read("fetched", in: folder), "https://pages.test\n")
        }
    }

    func testASavedSearchAsksEachTimeOnceItsActionIsPressed() async throws {
        let links = try shipped("Links")
        try await withPrivateHome { folder in
            try self.keep(#"[{"id":"1","title":"Shop: Big Cats","url":"https://shop.test/find?page=1&q=big+cats&sort=new#top","description":"Results for big cats"},{"id":"2","title":"My search","url":"https://a.test/?query=a"},{"id":"3","title":"Page","url":"https://a.test/?id=q"},{"id":"4","title":"Empty","url":"https://a.test/?q="}]"#, of: "links", in: folder)
            let before = try await links.items(timeout: 60).items
            XCTAssertEqual(before.map(\.hides), [["reveal"], ["reveal"], ["reveal", "ask"], ["reveal", "ask"]])

            for id in ["1", "2"] { try await links.perform("ask", input: "input.openspot.item=\(id)\n", timeout: 60) }

            let after = try await links.items(timeout: 60).items
            XCTAssertEqual(after.prefix(2).map(\.title), ["Shop", "My search"])
            XCTAssertEqual(after.first?.subtitle, "shop.test/find?page=1&q={query}&sort=new#top")
            XCTAssertEqual(after.prefix(2).map(\.placeholder), ["Query", "Query"])
            XCTAssertEqual(after.first?.hides, ["reveal", "ask"])
        }
    }

    func testTextHandedOverShowsOnlyTheLinksThatTakeIt() async throws {
        let links = try shipped("Links")
        try await withPrivateHome { folder in
            try self.keep(#"[{"id":"1","title":"Plain","url":"https://a.test"},{"id":"2","title":"One","url":"https://a.test/?q={q}"},{"id":"3","title":"Two","url":"https://a.test/{a}/{b}"}]"#, of: "links", in: folder)

            let frame = try await Self.answer(of: links, "show", input: "input.text=hello\n")

            XCTAssertEqual(frame.items.map(\.title), ["One", "Two"])
            XCTAssertEqual(frame.items.map(\.after), [.done, .done])
            try await links.perform("fill", input: "input.openspot.item=2\ninput.text=hello\n", timeout: 60)
            XCTAssertEqual(try self.read("opened", in: folder), "https://a.test/?q=hello\n")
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
            XCTAssertEqual(item.hides, ["reveal", "ask"])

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
            XCTAssertEqual(all.map(\.title), ["Downloads", "Documents", "Google", "GitHub", "Mine", "Site: Another"])
            XCTAssertEqual(selected[0], selected[1])
        }
    }

    private func imported(_ list: String, to links: Spot) async throws -> String {
        let runs = await Self.runs(of: links)
        return try await runs.answer(of: links, "import", input: "input.links=\(list)\n", limit: 60)
    }

    func testAScriptAddsManyLinksWithTheirFoldersAndEachPageOnce() async throws {
        let links = try shipped("Links")
        let list = #"[{"url":"https://loose.test/","title":"Loose","added":5},{"url":"https://dash.cloudflare.com/","title":"Home","folder":"Favorites"},{"url":"https://dashboard.stripe.com/refunds?a=1","title":"Refunds | Stripe","folder":"Work"},{"url":"https://pages.test/a","folder":"Work"},{"url":"http://dash.cloudflare.com","title":"Again"},{"url":"javascript:void(0)"},{"title":"None"},null]"#
        try await withPrivateHome { folder in
            let said = try await self.imported(list, to: links)
            let items = try await links.items(timeout: 60).items
            let again = try await self.imported(list, to: links)
            let kept = try await links.items(timeout: 60).items

            XCTAssertEqual(said, "out=\nadded=4\nskipped=4\n")
            XCTAssertEqual(items.map(\.title), ["Downloads", "Documents", "Google", "GitHub", "Loose", "Cloudflare", "Stripe: Refunds", "Pages"])
            XCTAssertEqual(items.map(\.section), [nil, nil, nil, nil, nil, "Favorites", "Work", "Work"])
            XCTAssertEqual(items.last?.subtitle, "Keeps every page you write")
            XCTAssertTrue(items.last?.keywords.contains("Work") == true)
            XCTAssertEqual(again, "out=\nadded=0\nskipped=8\n")
            XCTAssertEqual(kept.map(\.run), items.map(\.run))
            XCTAssertFalse(FileManager.default.fileExists(atPath: folder.appendingPathComponent("selected").path))
        }
    }

    func testAnImportOfNoListSaysWhatItTakes() async throws {
        let links = try shipped("Links")
        try await withPrivateHome { _ in
            do {
                _ = try await self.imported("https://example.com", to: links)
                XCTFail("expected a failure")
            } catch let error as SpotError {
                XCTAssertEqual(error.reason, #"Links takes a JSON list, such as [{"url": "https://example.com", "folder": "Work"}]."#)
            }
        }
    }

    func testTheOrderFollowsTheSettingAndFoldersShowOnlyInYourOwn() async throws {
        let links = try shipped("Links")
        try await withPrivateHome { folder in
            try self.keep(#"[{"id":"1","title":"Old","url":"~/Old"},{"id":"2","title":"Mid","url":"~/Mid","folder":"Work","added":10,"used":90},{"id":"3","title":"New","url":"~/New","added":20}]"#, of: "links", in: folder)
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
            try self.keep(#"[{"id":"1","title":"One","url":"~/1","folder":"Work"},{"id":"2","title":"Two","url":"~/2","folder":"Home"},{"id":"3","title":"Three","url":"~/3","folder":"Work"}]"#, of: "links", in: folder)

            try await links.perform("move", input: "input.openspot.item=1\ninput.openspot.before=2\n", timeout: 60)
            let crossed = try await self.titles(of: links, order: "Your order")
            try await links.perform("move", input: "input.openspot.item=1\ninput.openspot.after=2\n", timeout: 60)
            let passed = try await self.titles(of: links, order: "Your order")

            XCTAssertEqual(crossed.map(\.title), ["Three", "One", "Two"])
            XCTAssertEqual(crossed.map(\.section), ["Work", "Home", "Home"])
            XCTAssertEqual(passed.map(\.title), ["Three", "Two", "One"])
        }
    }

    func testAPeekShowsTheWholeAddressAndDescriptionOfAWebLink() async throws {
        let links = try shipped("Links")
        try await withPrivateHome { folder in
            try self.keep(#"[{"id":"1","title":"Refunds","url":"https://stripe.com/refunds?x=1","description":"Every refund"}]"#, of: "links", in: folder)

            let items = try await links.items(timeout: 60).items
            let peek = try XCTUnwrap(items.first.flatMap(Peek.init(item:)))

            XCTAssertEqual(peek.look, .link("https://stripe.com/refunds?x=1", host: "stripe.com"))
            XCTAssertEqual(peek.caption, "Every refund")
            XCTAssertGreaterThan(peek.wordLines, 1)
        }
    }

    func testALinkOrAFolderIsFoundByItsOwnFolderInEachOrder() async throws {
        let links = try shipped("Links")
        try await withPrivateHome { folder in
            try self.keep(#"[{"id":"1","title":"Refunds","url":"https://stripe.com/refunds","folder":"Work"},{"id":"2","title":"Papers","url":"~/Papers","folder":"Work"}]"#, of: "links", in: folder)

            for order in ["Your order", "Recently added", "Recently used"] {
                let items = try await self.titles(of: links, order: order)
                XCTAssertEqual(items.map { $0.keywords.contains("Work") }, [true, true], order)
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

            XCTAssertEqual(items.map(\.title), ["Downloads", "Documents", "Google", "GitHub"])
            XCTAssertEqual(items.first?.subtitle, "~/Downloads")
            XCTAssertEqual(items.first?.iconFile, "~/Downloads")
            XCTAssertEqual(items.first?.hides, ["ask"])
            XCTAssertEqual(items.last?.placeholder, "Query")
            XCTAssertEqual(items.last?.subtitle, "github.com/search?q={query}")
            try await links.perform("fill", input: "input.openspot.item=google\ninput.openspot.text=big cats\n", timeout: 60)
            XCTAssertEqual(try self.read("opened", in: folder), "https://www.google.com/search?q=big%20cats\n")
        }
    }

    func testTwoQuickDeletesBothLand() async throws {
        let links = try shipped("Links")
        try await withPrivateHome { folder in
            let delete = try await self.action("delete", of: links)
            let items = try await links.items(timeout: 60).items
            let runs = await Self.runs(of: links)

            async let first = runs.answer(of: links, delete.id, input: "input.openspot.item=\(items[0].run)\n", limit: 60)
            async let second = runs.answer(of: links, delete.id, input: "input.openspot.item=\(items[1].run)\n", limit: 60)
            _ = try await (first, second)

            let left = try await links.items(timeout: 60).items
            XCTAssertEqual(left.map(\.title), ["Google", "GitHub"])
        }
    }

    func testANewLinkAndAnEditAtOnceBothLand() async throws {
        let links = try shipped("Links")
        try await withPrivateHome { folder in
            _ = try await links.items(timeout: 60)
            let runs = await Self.runs(of: links)

            async let first = runs.answer(of: links, "new", input: "input.title=Site\ninput.url=~/Site\n", limit: 60)
            async let second = runs.answer(of: links, "edit", input: "input.openspot.item=downloads\ninput.title=Loads\ninput.url=~/Downloads\n", limit: 60)
            _ = try await (first, second)

            let kept = try await links.items(timeout: 60).items
            XCTAssertEqual(kept.map(\.title), ["Loads", "Documents", "Google", "GitHub", "Site"])
        }
    }

    func testAChangeThatFailsLeavesTheLinksAsTheyWere() async throws {
        let links = try shipped("Links")
        try await withPrivateHome { folder in
            _ = try await links.items(timeout: 60)
            FileManager.default.createFile(atPath: folder.appendingPathComponent("write-fails").path, contents: nil)

            for (word, input) in [("new", "input.title=Site\ninput.url=~/Site\n"), ("add", "input.url=~/Site\n"), ("edit", "input.openspot.item=downloads\ninput.title=B\ninput.url=~/B\n"), ("delete", "input.openspot.item=downloads\n")] {
                do {
                    try await links.perform(word, input: input, timeout: 60)
                    XCTFail("\(word) did not fail")
                } catch let error as SpotError {
                    XCTAssertEqual(error.reason, "Openspot couldn't change your links, so the list is as it was.", word)
                }
            }

            let left = try await links.items(timeout: 60).items
            XCTAssertEqual(left.map(\.title), ["Downloads", "Documents", "Google", "GitHub"])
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

            XCTAssertEqual(item.iconFile, "~/My Work")
            XCTAssertEqual(try self.read("file-open", in: folder), "~/My Work\n")
        }
    }

    func testLinksShowsAFolderInFinder() async throws {
        let links = try shipped("Links")
        try await withPrivateHome { folder in
            try FileManager.default.createDirectory(at: folder.appendingPathComponent("home/Downloads"), withIntermediateDirectories: true)
            let items = try await links.items(timeout: 60).items
            let downloads = try XCTUnwrap(items.first { $0.title == "Downloads" })

            try await links.perform("reveal", input: "input.openspot.item=\(downloads.run)\n", timeout: 60)

            XCTAssertEqual(try self.read("file-open", in: folder), "~/Downloads --reveal\n")
        }
    }
}
