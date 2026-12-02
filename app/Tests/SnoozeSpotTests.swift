import JavaScriptCore
import XCTest
@testable import OpenspotCore

final class SnoozeSpotTests: XCTestCase {
    private let defaults = "{ morning: [8, 0], evening: [19, 0], later: 3, weekend: 6 }"

    private func context() throws -> JSContext {
        let file = Repo.root.appendingPathComponent("store/snooze.spot/snooze.js")
        let context = try XCTUnwrap(JSContext())
        context.evaluateScript("var written = (blocks) => blocks.map((b) => Object.entries(b).map(([k, v]) => `${k}=${v}`).join('\\n')).join('\\n\\n') + '\\n'")
        context.evaluateScript("""
        var asked = []
        var reads = {
          "in an hour": "2026-11-18T15:20:00", "later": "2026-11-18T17:20:00", "evening": "2026-11-18T19:00:00",
          "tomorrow": "2026-11-19T08:00:00", "weekend": "2026-11-21T08:00:00", "next week": "2026-11-23T08:00:00",
          "in a month": "2026-12-18T08:00:00", "2h": "2026-11-18T16:20:00", "tomorrow 9am": "2026-11-19T09:00:00",
          "monday": "2026-11-16T08:00:00",
        }
        var openspot = {
          call: (words, stdin) => {
            asked.push(words.join(" "))
            if (words[0] !== "date") return { stdout: "", stderr: "", code: 0 }
            const blocks = String(stdin || "").split("\\n").filter(Boolean).map((line) => `words=${line}\\n` + (reads[line] ? `item=x\\ntime=true\\nat=${reads[line]}\\n` : ""))
            return { stdout: blocks.join("\\n"), stderr: "", code: 0 }
          },
          blocks: (text) => text.split("\\n\\n").filter((b) => b.trim()).map((b) => Object.fromEntries(b.split("\\n").filter((l) => l.includes("=")).map((l) => [l.slice(0, l.indexOf("=")), l.slice(l.indexOf("=") + 1)]))),
        }
        """)
        context.evaluateScript(try String(contentsOf: file, encoding: .utf8).replacingOccurrences(of: "export default", with: "var handlers ="))
        XCTAssertNil(context.exception)
        return context
    }

    private func frame(_ call: String) throws -> [TextBlock] {
        let context = try context()
        let text = try XCTUnwrap(context.evaluateScript("written(\(call))")?.toString())
        XCTAssertNil(context.exception)
        return TextBlock.blocks(in: text)
    }

    private let now = "new Date(2026, 10, 18, 14, 20)"

    func testPickDateOffersTwelveDaysFromTheFirstWithATimeToCome() throws {
        let late = try frame("days(new Date(2026, 10, 20, 22, 30), \(defaults))").compactMap { $0.value("route") }
        let early = try frame("days(new Date(2026, 10, 20, 10, 0), \(defaults))").compactMap { $0.value("route") }

        XCTAssertEqual(late.count, 12)
        XCTAssertEqual(late.first, "date/2026-11-21")
        XCTAssertEqual(early.first, "date/2026-11-20")
    }

    func testADayOffersOnlyItsTimesToCome() throws {
        let titles = try frame("hours('date/2026-11-20', new Date(2026, 10, 20, 16, 0), \(defaults))").compactMap { $0.value("class") == nil ? nil : $0.value("title") }

        XCTAssertEqual(titles, ["Evening", "Night"])
    }

    func testEachTileIsTheMomentOfItsWordsAsDateReadReadsThemWithTheChoices() throws {
        let context = try context()
        let text = try XCTUnwrap(context.evaluateScript("written(pickSheet(\(now), { morning: [7, 30], evening: [18, 0], later: 2, weekend: 0 }, 'A tab'))")?.toString())
        let tiles = TextBlock.blocks(in: text).filter { $0.value("parent") == "tiles" }
        let asked = try XCTUnwrap(context.evaluateScript("asked.join('|')")?.toString())

        XCTAssertEqual(tiles.map { $0.value("title") ?? "" }, ["In an Hour", "Later", "Evening", "Tomorrow", "Weekend", "Next Week", "In a Month", "Someday", "Pick Date"])
        XCTAssertEqual(tiles.map { $0.value("detail") ?? "" }, ["15:20", "17:20", "19:00", "Thu 8:00", "Sat 8:00", "Mon 8:00", "Dec 18", "No date", "Choose…"])
        XCTAssertEqual(asked, "date read --morning 7:30 --evening 18:00 --later 2 --weekend sunday")
        XCTAssertEqual(TextBlock.blocks(in: text).first?.value("title"), "A tab")
    }

    func testATypedTimeIsTheFirstTileAndWithNothingToSnoozeTheRestIsTheNote() throws {
        let context = try context()
        let parts = { (text: String, hasSubject: Bool) in
            context.evaluateScript("JSON.stringify((({ moment, note }) => ({ at: moment ? iso(moment).slice(0, 16) : null, note: note ?? null }))(typedParts('\(text)', momentsOf(typedPhrases('\(text)', \(hasSubject)), \(self.now), \(self.defaults)), \(hasSubject))))")?.toString()
        }

        XCTAssertEqual(parts("2h", true), #"{"at":"2026-11-18T16:20","note":null}"#)
        XCTAssertEqual(parts("call mom tomorrow 9am", false), #"{"at":"2026-11-19T09:00","note":"call mom"}"#)
        XCTAssertEqual(parts("buy milk", false), #"{"at":null,"note":"buy milk"}"#)
        XCTAssertEqual(parts("buy milk", true), #"{"at":null,"note":null}"#)
        XCTAssertEqual(parts("monday", true), #"{"at":null,"note":null}"#)
    }

    func testTypedWordsThatNameNoTimeKeepOnlyTheTilesTheyName() throws {
        let tiles = try frame("pickSheet(\(now), \(defaults), '', 'tom')").filter { $0.value("parent") == "tiles" }

        XCTAssertEqual(tiles.compactMap { $0.value("title") }, ["Tomorrow"])
    }

    func testAPressForAnotherSpotGivesItsMomentAsUntil() throws {
        let context = try context()
        context.evaluateScript("""
        var out = {}
        handlers.press({ item: "someday", for: "asker" }, { settings: {} }).then((v) => { out.someday = v.until })
        handlers.press({ item: "2026-11-20T08:00:00+01:00", for: "asker" }, { settings: {} }).then((v) => { out.part = v.until })
        handlers.press({ item: "date", for: "asker" }, { settings: {} }).then((v) => { out.date = v === undefined })
        """)

        XCTAssertNil(context.exception)
        XCTAssertEqual(context.evaluateScript("JSON.stringify(out)")?.toString(), #"{"someday":"someday","part":"2026-11-20T08:00:00+01:00","date":true}"#)
    }

    func testTheSampleIsWhatTheSheetPrintsForALink() throws {
        let call = "sheet(new Date(2026, 10, 18, 14, 20), \(defaults), { url: 'https://example.com/slow-reading', title: 'The case for slow reading' })"
        let context = try context()
        let printed = try XCTUnwrap(context.evaluateScript("written(\(call))")?.toString())
        let kept = try String(contentsOf: Repo.root.appendingPathComponent("store/snooze.spot/samples/1-snooze-a-link.frame"), encoding: .utf8)

        XCTAssertEqual(kept, printed, "Save what the sheet prints for this call into store/snooze.spot/samples/1-snooze-a-link.frame.")
    }

    func testReturnOnSnoozeOpensItsSheet() throws {
        let folder = Repo.root.appendingPathComponent("store")
        let spot = try XCTUnwrap(try SpotsFolder(url: folder).scan().spots.first { $0.id == "snooze" })

        XCTAssertEqual(spot.mainAct, .sheet)
        XCTAssertEqual(spot.commands.map(\.id), ["waiting"])
    }
}
