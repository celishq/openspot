import JavaScriptCore
import XCTest
@testable import OpenspotCore

final class WishesSpotTests: XCTestCase {
    private let book = """
    # Wishes

    ## Books

    - [The Design of Everyday Things](https://shop.example/b) — 18 USD
      ![](https://shop.example/b.jpg)

    ## Plants

    - [Fern](https://plants.example/fern) — 12 EUR — in a pot

    ## Other

    - Red scarf

    """

    private func context(files: [String: String] = [:], settings: String = "{}", pages: [String: String] = [:], picked: String = "") throws -> JSContext {
        let file = Repo.spot("wishes").appendingPathComponent("wishes.js")
        let context = try XCTUnwrap(JSContext())
        context.setObject(try String(data: JSONSerialization.data(withJSONObject: files), encoding: .utf8), forKeyedSubscript: "filesJSON" as NSString)
        context.setObject(try String(data: JSONSerialization.data(withJSONObject: pages), encoding: .utf8), forKeyedSubscript: "pagesJSON" as NSString)
        context.evaluateScript("""
        var files = JSON.parse(filesJSON)
        var pages = JSON.parse(pagesJSON)
        var calls = []
        var clipboard = ""
        var store = {}
        var openspot = {
          call: (words, stdin) => {
            calls.push(words.join(" "))
            if (words[0] === "file" && words[1] === "read") return words[2] in files ? { stdout: files[words[2]], stderr: "", code: 0 } : { stdout: "", stderr: "missing", code: 1 }
            if (words[0] === "file" && words[1] === "write") {
              if (words[2].startsWith("/gone/")) return { stdout: "", stderr: "missing", code: 1 }
              files[words[2]] = stdin
              return { stdout: "", stderr: "", code: 0 }
            }
            if (words[0] === "file" && words[1] === "remove") delete files[words[2]]
            if (words[0] === "clipboard") clipboard = stdin
            return { stdout: "", stderr: "", code: 0 }
          },
          blocks: (text) => text.split("\\n\\n").filter((b) => b.trim()).map((b) => Object.fromEntries(b.split("\\n").filter((l) => l.includes("=")).map((l) => [l.slice(0, l.indexOf("=")), l.slice(l.indexOf("=") + 1)]))),
        }
        var env = {
          settings: \(settings),
          currency: "USD",
          cache: { get: (name) => store[name] ?? null, set: (name, value) => { store[name] = value } },
          notify: async (words) => { calls.push("notify " + words) },
          select: async (id) => { calls.push("select " + id) },
          fetch: async (url) => { calls.push("fetch " + url); const body = pages[url]; return { ok: body !== undefined, status: body === undefined ? 404 : 200, url, text: async () => body ?? "" } },
          folder: { pick: async () => \(String(reflecting: picked)) },
          setting: { set: async (key, value) => { calls.push("setting set " + key + " " + value) } },
          route: {
            push: async (route) => { calls.push("route push " + route) },
            back: async () => { calls.push("route back") },
            close: async () => { calls.push("route close") },
          },
          browser: {
            open: async (link) => { calls.push("browser open " + link) },
            page: async (link, options) => { calls.push("browser page " + link + (options && options.html ? " --html" : "")); return pages[link + " tab"] ?? "" },
          },
        }
        var written = (blocks) => (blocks || []).map((b) => Object.entries(b).flatMap(([k, v]) => v === undefined || v === null ? [] : (Array.isArray(v) ? v : [v]).map((one) => `${k}=${one}`)).join("\\n")).join("\\n\\n") + "\\n"
        var result
        """)
        let library = try XCTUnwrap(Bundle(for: InlineScript.self).url(forResource: "InlineScript", withExtension: "js"))
        context.evaluateScript(try String(contentsOf: library, encoding: .utf8))
        context.evaluateScript("const { words, group, item } = openspot.env(null, {}, [], {}, {}); Object.assign(env, { words, group, item })")
        context.evaluateScript(try String(contentsOf: file, encoding: .utf8).replacingOccurrences(of: "export default", with: "var handlers ="))
        XCTAssertNil(context.exception)
        return context
    }

    @discardableResult
    private func call(_ context: JSContext, _ handler: String, _ input: [String: String] = [:]) throws -> [TextBlock] {
        let json = try XCTUnwrap(String(data: JSONSerialization.data(withJSONObject: input), encoding: .utf8))
        context.evaluateScript("result = undefined; Promise.resolve(handlers['\(handler)'](\(json), env)).then((v) => { result = written(v) }, (e) => { result = 'error=' + e })")
        XCTAssertNil(context.exception)
        let text = try XCTUnwrap(context.evaluateScript("result")?.toString())
        XCTAssertFalse(text.hasPrefix("error="), text)
        return TextBlock.blocks(in: text)
    }

    private func value(_ context: JSContext, _ script: String) -> String {
        context.evaluateScript(script)?.toString() ?? ""
    }

    private func hex(_ text: String) -> String {
        "t" + Data(text.utf8).map { String(format: "%02x", $0) }.joined()
    }

    func testTheListGroupsWishesByTypeWithAPeekOfEachPictureAndYourTypesAtTheEnd() throws {
        let context = try context(files: ["Wishes.md": book])

        let blocks = try call(context, "show")

        XCTAssertEqual(blocks.compactMap { $0.value("class") == "font-section" ? $0.value("value") : nil }, ["Books", "Plants", "Other"])
        XCTAssertEqual(blocks.compactMap { $0.value("item") == nil ? nil : $0.value("title") }, ["The Design of Everyday Things", "Fern", "Red scarf", "Your types", "Share list"])
        let fern = try XCTUnwrap(blocks.first { $0.value("title") == "Fern" })
        XCTAssertEqual(fern.value("detail"), "€12 · plants.example · in a pot")
        XCTAssertEqual(fern.value("url"), "https://plants.example/fern")
        let peek = try XCTUnwrap(blocks.first { $0.value("picture") != nil })
        XCTAssertEqual(peek.value("value"), "https://shop.example/b.jpg")
        XCTAssertEqual(peek.value("class"), "size-32 rounded-inner")
    }

    func testEachOfTheFirstNineWishesTakesItsNumberKey() throws {
        let context = try context(files: ["Wishes.md": book])

        let blocks = try call(context, "show")

        XCTAssertEqual(blocks.first(where: { $0.value("role") == "list" })?.value("hotkeys"), "true")
    }

    func testTheListByPriceRangesTheWishesAndPutsTheOnesWithNoPriceLast() throws {
        let context = try context(files: ["Wishes.md": book], settings: "{ group: 'Price' }")

        let blocks = try call(context, "show")

        XCTAssertEqual(blocks.compactMap { $0.value("class") == "font-section" ? $0.value("value") : nil }, ["Under €25", "Under $25", "No price"])
    }

    func testALinkOpensAFormFilledFromThePageAndSaveKeepsItWithNoTrackingWords() throws {
        let link = "https://shop.example/p/1"
        let context = try context(files: ["Wishes.md": book], pages: [link + "?size=m": #"<meta property="og:title" content="Wool sweater"><meta property="og:image" content="https://shop.example/a.jpg"><meta property="product:price:amount" content="89"><meta property="product:price:currency" content="EUR">"#])

        let form = try call(context, "save", ["openspot.route": "add", "link": link + "?utm_source=x&size=m"])
        try call(context, "save", ["openspot.route": "add", "link": link + "?utm_source=x&size=m", "name": "Wool sweater", "price": "89 EUR", "type": hex("Clothes"), "picture": "https://shop.example/a.jpg"])

        XCTAssertEqual(form.first?.value("title"), "New wish")
        XCTAssertEqual(form.first { $0.value("field") == "name" }?.value("value"), "Wool sweater")
        XCTAssertEqual(form.first { $0.value("field") == "price" }?.value("value"), "89 EUR")
        XCTAssertEqual(form.first { $0.value("field") == "type" }?.value("value"), hex("Clothes"))
        XCTAssertTrue(value(context, "files['Wishes.md']").contains("## Clothes\n\n- [Wool sweater](https://shop.example/p/1?size=m) — 89 EUR\n  ![](https://shop.example/a.jpg)\n"), value(context, "files['Wishes.md']"))
        XCTAssertTrue(value(context, "calls.join('|')").contains("select w"))
        XCTAssertTrue(value(context, "calls.join('|')").hasSuffix("route back"), value(context, "calls.join('|')"))
    }

    func testAWishIsTypedByTheTitleKindAndLinkOfItsPage() throws {
        let pages = [
            "https://shop.example/p/10": "<title>Смартфон Pixel 9 128 ГБ</title>",
            "https://shop.example/p/11": "<title>Таємний сад</title>",
            "https://books.example/p/3": "<title>A Light in the Attic</title>",
            "https://shop.example/p/4": "<title>Oak bookcase</title>",
            "https://sens.example/t/": #"<title>Таємниця таємниць</title><div class="breadcrumbs"><ol><li>Інтернет-магазин книг</li><li>Проза</li></ol></div>"#,
            "https://shop.example/p/12": "<title>Kindle Paperwhite, Kindle Edition</title>",
        ]
        let context = try context(pages: pages)

        let types = try ["https://shop.example/p/10", "https://shop.example/p/11", "https://books.example/p/3", "https://shop.example/p/4", "https://sens.example/t/", "https://shop.example/p/12"].map { link in
            try call(context, "wish", ["url": link]).first { $0.value("field") == "type" }?.value("value")
        }

        XCTAssertEqual(types, ["Gadgets", "Other", "Books", "Home", "Books", "Books"].map(hex))
    }

    func testAddWishIsTheNewButtonThatOpensAPageAskingForTheLink() throws {
        let context = try context(files: ["Wishes.md": book])

        let new = try XCTUnwrap(try call(context, "show").first { $0.value("button") == "new" })
        try call(context, "new")
        let page = try call(context, "show", ["openspot.route": "add"])

        XCTAssertEqual(new.value("shortcut"), "cmd+n")
        XCTAssertEqual(new.value("scope"), "spot")
        XCTAssertTrue(value(context, "calls.join('|')").contains("route push add"))
        XCTAssertEqual(page.compactMap { $0.value("field") }, ["link"])
    }

    func testALinkHandedFromAChipShowsTheFilledFormAndItsActionSavesAndClosesTheSheet() throws {
        let link = "https://shop.example/p/6"
        let context = try context(files: ["Wishes.md": book], pages: [link: "<title>Desk lamp</title>"])

        let form = try call(context, "show", ["url": link, "openspot.title": "Desk lamp"])
        try call(context, "save", ["url": link, "link": link, "name": "Desk lamp", "type": hex("Home")])

        XCTAssertEqual(form.first?.value("form"), "save")
        XCTAssertEqual(form.first { $0.value("field") == "name" }?.value("value"), "Desk lamp")
        XCTAssertTrue(value(context, "files['Wishes.md']").contains("[Desk lamp](https://shop.example/p/6)"))
        XCTAssertTrue(value(context, "calls.join('|')").hasSuffix("route close"), value(context, "calls.join('|')"))
    }

    func testTheSheetShownAgainAfterTheSaveOfAChipsLinkListsTheWishesAndSelectsNothing() throws {
        let link = "https://shop.example/p/6"
        let context = try context(files: ["Wishes.md": book], pages: [link: "<title>Desk lamp</title>"])
        try call(context, "save", ["url": link, "link": link, "name": "Desk lamp", "type": hex("Home")])
        context.evaluateScript("calls = []")

        let shown = try call(context, "show", ["url": link])

        XCTAssertNil(shown.first?.value("form"))
        XCTAssertEqual(value(context, "calls.filter((one) => one.startsWith('select') || one.startsWith('notify')).length"), "0", value(context, "calls.join('|')"))
    }

    func testSaveReadsNoPageEvenWhenTheLinkChanged() throws {
        let link = "https://shop.example/p/8"
        let context = try context(files: ["Wishes.md": book], pages: [link: #"<title>Lamp</title><meta property="product:price:amount" content="40"><meta property="product:price:currency" content="EUR">"#])

        try call(context, "save", ["openspot.route": "add", "link": link])
        try call(context, "save", ["openspot.route": "add", "link": link + "/blue", "name": "Lamp", "price": "40 EUR", "type": hex("Home")])

        XCTAssertEqual(value(context, "calls.filter((one) => one.startsWith('fetch')).length"), "1")
        XCTAssertTrue(value(context, "files['Wishes.md']").contains("[Lamp](https://shop.example/p/8/blue) — 40 EUR"), value(context, "files['Wishes.md']"))
    }

    func testALinkWhosePageFailedBeforeIsReadAgain() throws {
        let link = "https://shop.example/p/7"
        let context = try context(pages: [link: #"<title>Star ornament</title><meta property="product:price:amount" content="18.02"><meta property="product:price:currency" content="EUR">"#])
        context.evaluateScript(#"store.page = JSON.stringify({ link: "\#(link)", page: { title: "", read: "false" } })"#)

        let form = try call(context, "wish", ["url": link])

        XCTAssertEqual(form.first { $0.value("field") == "name" }?.value("value"), "Star ornament")
    }

    func testAShopThatHidesItsPageIsReadFromAnOpenTab() throws {
        let link = "https://shop.example/p/2"
        let context = try context(pages: [link: "<title>Just a moment...</title>", link + " tab": #"<title>Seneka moralni lysty</title><meta property="product:price:amount" content="320"><meta property="product:price:currency" content="UAH"><p>ISBN 978-617-12-0000-0</p>"#])

        let form = try call(context, "wish", ["url": link])

        XCTAssertEqual(form.first { $0.value("field") == "name" }?.value("value"), "Seneka moralni lysty")
        XCTAssertEqual(form.first { $0.value("field") == "price" }?.value("value"), "320 UAH")
        XCTAssertEqual(form.first { $0.value("field") == "type" }?.value("value"), hex("Books"))
        XCTAssertTrue(value(context, "calls.join('|')").contains("browser page \(link) --html"))
    }

    func testATextThatIsNoLinkOpensTheFormWithItAsTheNameAndSaveKeepsItWithNoLink() throws {
        let context = try context(files: ["Wishes.md": "# Wishes\n"])

        let form = try call(context, "wish", ["text": "Red boots"])
        try call(context, "save", ["openspot.route": "add", "link": "", "name": "Red boots", "type": hex("Other")])

        XCTAssertEqual(form.first { $0.value("field") == "name" }?.value("value"), "Red boots")
        XCTAssertTrue(value(context, "files['Wishes.md']").contains("## Other\n\n- Red boots\n"), value(context, "files['Wishes.md']"))
    }

    func testALinkInThePanelsSearchOffersAddToWishes() throws {
        let rows = try call(try context(), "search", ["openspot.query": "https://shop.example/x"])

        XCTAssertEqual(rows.first?.value("title"), "Add to Wishes")
        XCTAssertEqual(rows.first?.value("url"), "https://shop.example/x")
    }

    func testAddTypeAsksForTheNameAndBringsTheWishBackWithItChosen() throws {
        let context = try context(files: ["Wishes.md": book])
        let id = try XCTUnwrap(try call(context, "show").first { $0.value("title") == "The Design of Everyday Things" }?.value("item"))

        let asked = try call(context, "update", ["openspot.route": "edit/\(id)", "type": "new", "link": "https://shop.example/b", "name": "Design"])
        let back = try call(context, "update", ["openspot.route": "edit/\(id)", "newtype": "Garden"])

        XCTAssertEqual(asked.first?.value("title"), "New type")
        XCTAssertEqual(back.first { $0.value("field") == "name" }?.value("value"), "Design")
        XCTAssertEqual(back.first { $0.value("field") == "type" }?.value("value"), hex("Garden"))
        XCTAssertTrue(value(context, "files['Wishes.md']").contains("## Garden\n"))
    }

    func testYourTypesListsYourOwnAndDeletingOneMovesItsWishesToOther() throws {
        let context = try context(files: ["Wishes.md": book])

        let page = try call(context, "show", ["openspot.route": "types"])
        try call(context, "remove", ["openspot.item": hex("Plants")])
        let after = value(context, "files['Wishes.md']")

        XCTAssertEqual(page.compactMap { $0.value("item") }, [hex("Plants")])
        XCTAssertFalse(after.contains("## Plants"))
        XCTAssertTrue(after.contains("## Other\n\n- [Fern](https://plants.example/fern) — 12 EUR — in a pot\n- Red scarf\n"), after)
    }

    func testRemoveTakesAWishOutAndTheEditFormHoldsItsValues() throws {
        let context = try context(files: ["Wishes.md": book])
        let blocks = try call(context, "show")
        let fern = try XCTUnwrap(blocks.first { $0.value("title") == "Fern" }?.value("item"))

        try call(context, "edit", ["openspot.item": fern])
        let form = try call(context, "show", ["openspot.route": "edit/\(fern)"])
        try call(context, "remove", ["openspot.item": fern])

        XCTAssertTrue(value(context, "calls.join('|')").contains("route push edit/\(fern)"))
        XCTAssertEqual(form.first { $0.value("field") == "notes" }?.value("value"), "in a pot")
        XCTAssertEqual(form.first { $0.value("field") == "price" }?.value("value"), "12 EUR")
        XCTAssertFalse(value(context, "files['Wishes.md']").contains("Fern"))
        XCTAssertTrue(value(context, "files['Wishes.md']").contains("## Plants\n"))
    }

    func testShareCopiesTheListAsText() throws {
        let context = try context(files: ["Wishes.md": book])

        try call(context, "press", ["openspot.item": "share"])

        XCTAssertEqual(value(context, "clipboard"), "My wishlist\n\nBooks\n• The Design of Everyday Things — $18\n  https://shop.example/b\n\nPlants\n• Fern — €12\n  Note: in a pot\n  https://plants.example/fern\n\nOther\n• Red scarf\n")
    }

    func testKeepInMovesTheListIntoThePickedFolderAndAFolderThatIsGoneIsNotWritten() throws {
        let moved = try context(files: ["Wishes.md": book], picked: "/Vault")
        try call(moved, "folder")
        let gone = try context(files: ["Wishes.md": book], settings: "{ folder: '/gone' }")
        try call(gone, "remove", ["openspot.item": "x"])

        XCTAssertEqual(value(moved, "files['/Vault/Wishes.md']"), book)
        XCTAssertEqual(value(moved, "'Wishes.md' in files"), "false")
        XCTAssertTrue(value(moved, "calls.join('|')").contains("file remove Wishes.md|"))
        XCTAssertTrue(value(moved, "calls.join('|')").contains("setting set folder /Vault"))
        XCTAssertTrue(value(gone, "calls.join('|')").contains("notify Wishes can't write Wishes.md in /gone."))
    }

    func testATitleWithBracketsComesBackFromWishesMdAsItWasSaved() throws {
        let context = try context(files: ["Wishes.md": "# Wishes\n"])

        try call(context, "save", ["openspot.route": "add", "link": "", "name": "Design [2nd] book", "type": hex("Books")])
        try call(context, "save", ["openspot.route": "add", "link": "", "name": "Lamp", "type": hex("Home")])
        let titles = try call(context, "show").compactMap { $0.value("item") == nil ? nil : $0.value("title") }

        XCTAssertTrue(titles.contains("Design [2nd] book"), "\(titles)")
    }

    private func page(_ html: String, at url: String) throws -> [String: String] {
        let context = try context()
        context.setObject(html, forKeyedSubscript: "pageHTML" as NSString)
        let json = value(context, "JSON.stringify(pageOf(pageHTML, \(String(reflecting: url))))")
        return try JSONDecoder().decode([String: String].self, from: Data(json.utf8))
    }

    func testAPageGivesItsNamePricePictureAndKind() throws {
        XCTAssertEqual(try page(#"<meta property="og:title" content="Wool sweater | Shop"><meta content="https://shop.example/a.jpg" property="og:image"><meta property="product:price:amount" content="89.00"><meta property="product:price:currency" content="EUR">"#, at: "https://shop.example/p/1"),
                       ["title": "Wool sweater", "price": "89", "currency": "EUR", "picture": "https://shop.example/a.jpg", "read": "true"])
        XCTAssertEqual(try page(#"<title>Tom&#39;s &amp; Co headphones</title><script type="application/ld+json">{"@type":"Product","image":["\/img\/h.jpg"],"offers":{"price":"1.299,50","priceCurrency":"UAH"}}</script>"#, at: "https://shop.example/p/2"),
                       ["title": "Tom's & Co headphones", "price": "1299.50", "currency": "UAH", "picture": "https://shop.example/img/h.jpg", "kind": "Product", "read": "true"])
        XCTAssertEqual(try page(#"<title>Таємниця таємниць</title><div class="breadcrumbs"><ol><li>Інтернет-магазин книг</li><li>Проза</li></ol></div>"#, at: "https://sens.example/taiemnytsia/"),
                       ["title": "Таємниця таємниць", "kind": "Інтернет-магазин книг Проза", "read": "true"])
        XCTAssertEqual(try page(#"<title>Таємниця таємниць</title><dl><dt>Видавництво</dt><dd>КСД</dd><dt>Кількість сторінок</dt><dd>608</dd></dl>"#, at: "https://shop.example/p/9"),
                       ["title": "Таємниця таємниць", "kind": "Book", "read": "true"])
        XCTAssertEqual(try page("<title>Таємний сад</title><p>Видавництво не вказано</p>", at: "https://shop.example/p/11"), ["title": "Таємний сад", "read": "true"])
        XCTAssertEqual(try page(#"<title>A Light in the Attic | Books</title><p class="price_color">£51.77</p>"#, at: "https://books.example/p/3"),
                       ["title": "A Light in the Attic", "price": "51.77", "currency": "GBP", "read": "true"])
        XCTAssertEqual(try page(#"<meta property="og:title" content="Oak bookcase"><span class="price-note">Ask us</span>"#, at: "https://shop.example/p/4"), ["title": "Oak bookcase", "read": "true"])
        XCTAssertEqual(try page("<title>Just a moment...</title>", at: "https://shop.example/seneka-moralni-lysty-p123.html"), ["title": "Seneka moralni lysty", "read": "false"])
    }
}
