import JavaScriptCore
import XCTest
@testable import OpenspotCore

final class RemindersSpotTests: XCTestCase {
    private let defaults = "{ morning: [8, 0], evening: [19, 0], later: 3, weekend: 6 }"

    private func context() throws -> JSContext {
        let context = try XCTUnwrap(JSContext())
        context.evaluateScript("""
        var asked = []
        var reads = {
          "in an hour": "2026-11-18T15:20:00", "later": "2026-11-18T17:20:00", "evening": "2026-11-18T19:00:00",
          "tomorrow": "2026-11-19T08:00:00", "weekend": "2026-11-21T08:00:00", "next week": "2026-11-23T08:00:00",
          "in a month": "2026-12-18T08:00:00", "2h": "2026-11-18T16:20:00", "tomorrow 9am": "2026-11-19T09:00:00",
          "monday": "2026-11-16T08:00:00",
        }
        var openspot = {
          ask: async (call, words, stdin) => {
            asked.push(words.join(" "))
            if (words[0] === "link") return { output: "url=" + words[words.length - 1] + (words.includes("--cached") ? "" : "\\nicon=/cache/youtube.png") + "\\n", errors: "", code: 0 }
            if (words[0] !== "date") return { output: "", errors: "", code: 0 }
            const blocks = String(stdin || "").split("\\n").filter(Boolean).map((line) => `words=${line}\\n` + (reads[line] ? `item=x\\ntime=true\\nat=${reads[line]}\\n` : ""))
            return { output: blocks.join("\\n"), errors: "", code: 0 }
          },
        }
        """)
        let library = try XCTUnwrap(Bundle(for: InlineScript.self).url(forResource: "InlineScript", withExtension: "js"))
        context.evaluateScript(try String(contentsOf: library, encoding: .utf8))
        let spot = try XCTUnwrap(try Repo.scan("reminders"))
        context.setObject(UseCommand.spec(for: spot.uses, nouns: CommandNoun.all, isBuiltIn: false), forKeyedSubscript: "spec" as NSString)
        context.evaluateScript("var env = openspot.env(null, spec, [], {}, {})")
        try SpotScript.load("reminders", into: context)
        return context
    }

    private func written(_ call: String, in context: JSContext) throws -> String {
        context.evaluateScript("var shown = undefined; Promise.resolve(\(call)).then((blocks) => { shown = openspot.answer(blocks) })")
        XCTAssertNil(context.exception)
        return try XCTUnwrap(context.evaluateScript("shown")?.toString())
    }

    private func frame(_ call: String) throws -> [TextBlock] {
        TextBlock.blocks(in: try written(call, in: try context()))
    }

    private let now = "new Date(2026, 10, 18, 14, 20)"

    func testTheSheetOfALinkAndAWaitingRowShowALinkAndReadNoSite() throws {
        let context = try context()
        let sheet = try written("header(subjectOf({ url: 'https://www.youtube.com/watch?v=1', 'openspot.title': 'A video' }), env).then((one) => [one])", in: context)
        let row = try written("waitingRow({ url: 'x-apple-reminder://1', title: 'A video', page: 'https://www.youtube.com/watch?v=1' }, env).then((one) => [one])", in: context)
        let asked = context.evaluateScript("asked.filter((words) => words.startsWith('link')).join(' | ')")?.toString()

        XCTAssertNil(context.exception)
        XCTAssertEqual(TextBlock.blocks(in: sheet).first?.value("icon"), "link")
        XCTAssertEqual(TextBlock.blocks(in: row).first?.value("icon"), "link")
        XCTAssertEqual(asked, "")
    }

    func testEachTileIsTheMomentOfItsWordsAsDateReadReadsThemWithTheChoices() throws {
        let context = try context()
        let text = try written("pickSheet(\(now), { morning: [7, 30], evening: [18, 0], later: 2, weekend: 0 }, 'A tab', env)", in: context)
        let tiles = TextBlock.blocks(in: text).filter { $0.value("parent") == "tiles" }
        let asked = try XCTUnwrap(context.evaluateScript("asked.join('|')")?.toString())

        XCTAssertEqual(tiles.map { $0.value("title") ?? "" }, ["Later Today", "This Evening", "Tomorrow", "Weekend", "Next Week", "Someday"])
        XCTAssertEqual(tiles.map { $0.value("detail") ?? "" }, ["17:20", "19:00", "Thu 8:00", "Sat 8:00", "Mon 8:00", "No date"])
        XCTAssertEqual(asked, "date read --morning 7:30 --evening 18:00 --later 2 --weekend sunday")
        XCTAssertEqual(TextBlock.blocks(in: text).first?.value("title"), "A tab")
    }

    private func due(_ context: JSContext, isRefused: Bool) {
        context.evaluateScript("""
        var acts = []
        var ticked = []
        var due = {
          settings: {},
          reminders: {
            in: async () => ["a", "b"].filter((id) => !ticked.includes(id)).map((id) => `url=${id}\\ntitle=${id}\\npage=https://example.com/${id}\\ndue=2020-01-01T00:00:00\\n`).join("\\n"),
            done: async (id) => { ticked.push(id); acts.push("done " + id) },
          },
          browser: { open: async (page) => { if (\(isRefused) && page.endsWith("a")) throw new Error("Openspot cannot open it."); acts.push("open " + page.slice(-1)) } },
          timer: { list: async () => "", add: async () => {}, remove: async () => {} },
          notify: async (words) => { acts.push(words) },
        }
        """)
    }

    func testALinkThatDoesNotOpenStaysWaitingAndTheNextOneStillOpens() throws {
        let context = try context()
        due(context, isRefused: true)

        context.evaluateScript("sync(due).then(() => { acts.push('end') }, (error) => { acts.push('failed ' + error.message) })")

        XCTAssertEqual(context.evaluateScript("acts.join('|')")?.toString(), "Openspot cannot open it. a still waits.|open b|done b|Opened b again.|end")
    }

    func testAPressOnALinkThatDoesNotOpenFailsAndTicksNothing() throws {
        let context = try context()
        due(context, isRefused: true)

        context.evaluateScript("bringBack({ url: 'a', title: 'a', page: 'https://example.com/a' }, due).then(() => { acts.push('end') }, (error) => { acts.push('failed ' + error.message) })")

        XCTAssertEqual(context.evaluateScript("acts.join('|')")?.toString(), "failed Openspot cannot open it.")
    }

    func testTwoSyncsAtOnceOpenEachLinkOnce() throws {
        let context = try context()
        due(context, isRefused: false)

        context.evaluateScript("Promise.all([sync(due), sync(due)])")

        XCTAssertEqual(context.evaluateScript("acts.filter((one) => one.startsWith('open')).join('|')")?.toString(), "open a|open b")
    }

    func testLaterAndThisEveningShowOnlyWhileTheirMomentIsToday() throws {
        let tiles = try frame("pickSheet(new Date(2026, 10, 18, 22, 30), \(defaults), '', env)").filter { $0.value("parent") == "tiles" }

        XCTAssertFalse(tiles.contains { ["Later Today", "This Evening"].contains($0.value("title") ?? "") })
    }

    func testATypedTimeIsTheOneTile() throws {
        let tiles = try frame("pickSheet(\(now), \(defaults), '', env, '2h')").filter { $0.value("parent") == "tiles" }

        XCTAssertEqual(tiles.map { $0.value("item") ?? "" }.count, 1)
        XCTAssertEqual(tiles.first?.value("detail"), "16:20")
    }

    func testTypedWordsThatNameNoTimeKeepOnlyTheTilesTheyName() throws {
        let tiles = try frame("pickSheet(\(now), \(defaults), '', env, 'tom')").filter { $0.value("parent") == "tiles" }

        XCTAssertEqual(tiles.compactMap { $0.value("title") }, ["Tomorrow"])
    }

    func testAPressForAnotherSpotGivesItsMomentAsUntil() throws {
        let context = try context()
        context.evaluateScript("""
        var out = {}
        handlers.press({ "openspot.item": "someday", "openspot.for": "asker" }, { settings: {} }).then((v) => { out.someday = v.until })
        handlers.press({ "openspot.item": "2026-11-20T08:00:00+01:00", "openspot.for": "asker" }, { settings: {} }).then((v) => { out.part = v.until })
        """)

        XCTAssertNil(context.exception)
        XCTAssertEqual(context.evaluateScript("JSON.stringify(out)")?.toString(), #"{"someday":"someday","part":"2026-11-20T08:00:00+01:00"}"#)
    }

    func testRemindPreviewsTheReminderOfTheWordsAroundItAndItsCommandAddsIt() throws {
        let spot = try XCTUnwrap(try Repo.scan("reminders"))
        XCTAssertEqual(spot.triggers.commands, ["remind"])
        let context = try context()
        context.evaluateScript("""
        var toasts = []
        var none = []
        openspot.ask = async (call, words) => {
          asked.push(words.join(" "))
          return { output: "item=reminder:new\\ntitle=Call Ana\\ndetail=Tomorrow 09:00 · Family\\n", errors: "", code: 0 }
        }
        handlers.search({ "openspot.query": "Call /reminders" }, env).then((rows) => { none.push(rows.length) })
        handlers.search({ "openspot.query": "Call Ana" }, env).then((rows) => { none.push(rows.length) })
        var preview = ""
        handlers.search({ "openspot.query": "Call Ana tomorrow /remind 9am" }, env).then((rows) => { preview = openspot.answer(rows) })
        env.notify = async (text) => { toasts.push(text) }
        handlers.command({ "openspot.text": "Call Ana tomorrow 9am" }, env)
        """)

        XCTAssertNil(context.exception)
        let row = try XCTUnwrap(TextBlock.blocks(in: context.evaluateScript("preview")?.toString() ?? "").first)
        XCTAssertEqual(row.value("item"), "add-reminder")
        XCTAssertEqual(row.value("title"), "Call Ana")
        XCTAssertEqual(row.value("detail"), "Tomorrow 09:00 · Family")
        XCTAssertEqual(row.value("data.words"), "Call Ana tomorrow 9am")
        XCTAssertEqual(context.evaluateScript("none.join(',')")?.toString(), "0,0")
        XCTAssertEqual(context.evaluateScript("asked.join('|')")?.toString(), "reminders add --dry-run Call Ana tomorrow 9am|reminders add Call Ana tomorrow 9am")
        XCTAssertEqual(context.evaluateScript("toasts.join('|')")?.toString(), "Added Call Ana.")
    }

    func testAnEmptyListSaysWhatRemindersDoesAndOffersOnlyToOpenTheList() throws {
        let blocks = try frame("emptyPage()")

        XCTAssertTrue(Set(blocks.compactMap { $0.value("text") }).isSuperset(of: ["title", "line", "type-title", "type-detail"]))
        XCTAssertEqual(blocks.compactMap { $0.value("button") }, ["open-list"])
        XCTAssertEqual(blocks.compactMap { $0.value("item") }, [])
    }

}
