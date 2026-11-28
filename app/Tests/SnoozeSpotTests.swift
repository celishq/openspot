import JavaScriptCore
import XCTest
@testable import OpenspotCore

final class SnoozeSpotTests: XCTestCase {
    private let defaults = "{ morning: [8, 0], evening: [19, 0], later: 3, weekend: 6 }"

    private func times(at now: String, choices: String? = nil) throws -> [String: String] {
        let file = Repo.root.appendingPathComponent("spots/snooze.spot/snooze.js")
        let context = try XCTUnwrap(JSContext())
        context.evaluateScript(try String(contentsOf: file, encoding: .utf8).replacingOccurrences(of: "export default", with: "var handlers ="))
        let script = """
        (() => {
          const moments = times(new Date(\(now)), \(choices ?? defaults))
          const out = {}
          for (const id in moments) out[id] = iso(moments[id]).slice(0, 16)
          return JSON.stringify(out)
        })()
        """
        let text = try XCTUnwrap(context.evaluateScript(script)?.toString())
        XCTAssertNil(context.exception)
        return try XCTUnwrap(JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: String])
    }

    private func frame(_ call: String) throws -> [TextBlock] {
        let file = Repo.root.appendingPathComponent("spots/snooze.spot/snooze.js")
        let context = try XCTUnwrap(JSContext())
        context.evaluateScript("var written = (blocks) => blocks.map((b) => Object.entries(b).map(([k, v]) => `${k}=${v}`).join('\\n')).join('\\n\\n') + '\\n'")
        context.evaluateScript(try String(contentsOf: file, encoding: .utf8).replacingOccurrences(of: "export default", with: "var handlers ="))
        let text = try XCTUnwrap(context.evaluateScript("written(\(call))")?.toString())
        XCTAssertNil(context.exception)
        return TextBlock.blocks(in: text)
    }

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

    func testAPressOfATileGivesItsMomentAsUntilAndPickTitlesTheSheet() throws {
        let file = Repo.root.appendingPathComponent("spots/snooze.spot/snooze.js")
        let context = try XCTUnwrap(JSContext())
        context.evaluateScript("var written = (blocks) => blocks.map((b) => Object.entries(b).map(([k, v]) => `${k}=${v}`).join('\\n')).join('\\n\\n') + '\\n'")
        context.evaluateScript(try String(contentsOf: file, encoding: .utf8).replacingOccurrences(of: "export default", with: "var handlers ="))
        context.evaluateScript("""
        var out = {}
        handlers.press({ item: "someday", for: "asker" }, { settings: {} }).then((v) => { out.someday = v.until })
        handlers.press({ item: "2026-11-20T08:00:00+01:00", for: "asker" }, { settings: {} }).then((v) => { out.part = v.until })
        handlers.press({ item: "date", for: "asker" }, { settings: {} }).then((v) => { out.date = v === undefined })
        handlers.pick({ title: "A tab" }, { settings: {} }).then((v) => { out.pick = written(v).split("\\n\\n")[0] })
        """)

        XCTAssertNil(context.exception)
        let out = try XCTUnwrap(context.evaluateScript("JSON.stringify(out)")?.toString())
        XCTAssertEqual(out, #"{"someday":"someday","part":"2026-11-20T08:00:00+01:00","date":true,"pick":"frame=\ntitle=A tab"}"#)
    }

    private func typed(_ text: String) throws -> [TextBlock] {
        let file = Repo.root.appendingPathComponent("spots/snooze.spot/snooze.js")
        let context = try XCTUnwrap(JSContext())
        context.evaluateScript("var written = (blocks) => blocks.map((b) => Object.entries(b).map(([k, v]) => `${k}=${v}`).join('\\n')).join('\\n\\n') + '\\n'")
        context.evaluateScript("""
        var openspot = { call: (words) => ({ stdout: { "2h": "item=2026-11-18 16:20\\ntime=true\\n", "next christmas": "item=2026-12-25\\ntime=false\\n", "monday": "item=2026-11-16\\ntime=false\\n" }[words[2]] || "" }) }
        """)
        context.evaluateScript(try String(contentsOf: file, encoding: .utf8).replacingOccurrences(of: "export default", with: "var handlers ="))
        let text = try XCTUnwrap(context.evaluateScript("written(sheet(new Date(2026, 10, 18, 14, 20), \(defaults), '', '\(text)'))")?.toString())
        XCTAssertNil(context.exception)
        return TextBlock.blocks(in: text).filter { $0.value("parent") == "tiles" }
    }

    func testATypedTimeIsTheFirstTileAndADayWithNoTimeTakesTheMorning() throws {
        let hours = try typed("2h")
        let christmas = try typed("next christmas")

        XCTAssertEqual(hours.first?.value("item")?.prefix(16), "2026-11-18T16:20")
        XCTAssertEqual(hours.first?.value("title"), "Today")
        XCTAssertEqual(hours.first?.value("detail"), "16:20")
        XCTAssertEqual(christmas.first?.value("item")?.prefix(16), "2026-12-25T08:00")
        XCTAssertEqual(christmas.first?.value("title"), "Dec 25")
    }

    func testTypedWordsKeepOnlyTheTilesTheyNameAndATimeGoneByShowsNoTile() throws {
        XCTAssertEqual(try typed("tom").compactMap { $0.value("title") }, ["Tomorrow"])
        XCTAssertEqual(try typed("monday").count, 0)
        XCTAssertEqual(try typed("xyz").count, 0)
        XCTAssertEqual(try typed("").count, 9)
    }

    func testReturnOnSnoozeOpensItsListAndItsKeysSnoozeTheTabOrBringAllBack() throws {
        let folder = Repo.root.appendingPathComponent("spots")
        let spot = try XCTUnwrap(try SpotsFolder(url: folder).scan().spots.first { $0.id == "snooze" })

        XCTAssertEqual(spot.mainAct, .sheet)
        XCTAssertEqual(spot.commands.map(\.id), ["snooze", "wake"])
    }

    func testEachTileOfAWednesdayAfternoon() throws {
        let moments = try times(at: "2026, 10, 18, 14, 20")

        XCTAssertEqual(moments, [
            "hour": "2026-11-18T15:20",
            "later": "2026-11-18T17:20",
            "evening": "2026-11-18T19:00",
            "tomorrow": "2026-11-19T08:00",
            "weekend": "2026-11-21T08:00",
            "week": "2026-11-23T08:00",
            "month": "2026-12-18T08:00",
        ])
    }

    func testLateInTheEveningLaterAndThisEveningMoveToTomorrow() throws {
        let moments = try times(at: "2026, 10, 18, 22, 5")

        XCTAssertEqual(moments["later"], "2026-11-19T08:00")
        XCTAssertEqual(moments["evening"], "2026-11-19T19:00")
    }

    func testAfterMidnightLaterIsThisMorning() throws {
        let moments = try times(at: "2026, 10, 20, 1, 5")

        XCTAssertEqual(moments["later"], "2026-11-20T08:00")
        XCTAssertEqual(moments["evening"], "2026-11-20T19:00")
    }

    func testOnAWeekendThisWeekendIsTheNextOne() throws {
        XCTAssertEqual(try times(at: "2026, 10, 21, 10, 0")["weekend"], "2026-11-28T08:00")
        XCTAssertEqual(try times(at: "2026, 10, 22, 10, 0")["weekend"], "2026-11-28T08:00")
    }

    func testOnAMondayNextWeekIsTheMondayAfter() throws {
        XCTAssertEqual(try times(at: "2026, 10, 23, 9, 0")["week"], "2026-11-30T08:00")
    }

    func testInAMonthKeepsToTheLastDayOfAShortMonth() throws {
        XCTAssertEqual(try times(at: "2027, 0, 31, 9, 0")["month"], "2027-02-28T08:00")
    }

    func testTheChoicesOfThePersonMoveTheHours() throws {
        let moments = try times(at: "2026, 10, 18, 14, 20", choices: "{ morning: [7, 30], evening: [18, 0], later: 2, weekend: 0 }")

        XCTAssertEqual(moments["later"], "2026-11-18T16:20")
        XCTAssertEqual(moments["evening"], "2026-11-18T18:00")
        XCTAssertEqual(moments["tomorrow"], "2026-11-19T07:30")
        XCTAssertEqual(moments["weekend"], "2026-11-22T07:30")
    }
}
