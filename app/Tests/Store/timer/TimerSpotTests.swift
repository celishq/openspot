import JavaScriptCore
import XCTest
@testable import OpenspotCore

final class TimerSpotTests: XCTestCase {
    private func context() throws -> JSContext {
        let context = try XCTUnwrap(JSContext())
        context.evaluateScript("""
        var openspot = { \(SpotScript.blocks) }
        var now = new Date("2026-12-24T14:20:00Z").getTime()
        var reads = { "15:30": "2026-12-24T15:30:00Z", "13:00": "2026-12-24T13:00:00Z", "5:00": "2026-12-24T17:00:00Z", "2:00": "2026-12-24T14:00:00Z" }
        var env = {
          locale: "en-GB", settings: { presets: "5m, 4m tea, nonsense, 25h" },
          date: { read: async (_, { stdin }) => stdin.split("\\n").map((line) => `words=${line}\\n` + (reads[line] ? `item=x\\ntime=true\\nat=${reads[line]}\\n` : "")).join("\\n") },
        }
        """)
        try SpotScript.load("timer", into: context)
        return context
    }

    private func asked(_ texts: [String]) throws -> [String] {
        let context = try context()
        let list = String(decoding: try JSONEncoder().encode(texts), as: UTF8.self)
        context.evaluateScript("var out; Promise.all(\(list).map((text) => asked(text, now, env))).then((all) => { out = all.map((one) => one ? `${one.seconds} ${one.name}`.trim() : 'none') })")
        XCTAssertNil(context.exception)
        return try XCTUnwrap(context.evaluateScript("out")?.toArray() as? [String])
    }

    func testWordsGiveALengthAndANameInAnyOrder() throws {
        let cases = [
            ("timer 10m tea", "600 Tea"), ("10 min timer", "600"), ("/timer 1h 30m laundry", "5400 Laundry"), ("90s", "90"),
            ("tea for 4 minutes", "240 Tea"), ("timer for 10-minute break", "600 Break"), ("half an hour", "1800"), ("an hour and 5 minutes", "3900"),
            ("1.5 hours of deep work", "5400 Deep work"), ("10", "600"), ("10 tea", "600 Tea"),
            ("1h30m tea", "5400 Tea"), ("10m5s", "605"), ("1h30", "5400"), ("1h 30 tea", "5400 Tea"), ("2 and a half hours", "9000"),
            ("an hour and a half", "5400"), ("half hour nap", "1800 Nap"), ("quarter of an hour", "900"), ("three quarters of an hour", "2700"),
            ("set a timer for 5 minutes", "300"), ("set a 5 minute timer for eggs", "300 Eggs"), ("start a timer 10m tea", "600 Tea")
        ]

        XCTAssertEqual(try asked(cases.map(\.0)), cases.map(\.1))
    }

    func testAnEndTimeGivesTheLengthToItAndAPastOneIsTomorrow() throws {
        XCTAssertEqual(try asked(["until 15:30", "timer until 15:30 tea", "tea until 15:30", "until 13:00", "until 5", "until 5 tea", "until 2"]), ["4200", "4200 Tea", "4200 Tea", "81600", "9600", "9600 Tea", "42000"])
    }

    func testWordsWithNoLengthAskForNoTimer() throws {
        XCTAssertEqual(try asked(["", "timer", "tea", "0m", "0", "iphone 15 timer", "until dec 25", "until", "till late 5"]), Array(repeating: "none", count: 9))
    }

    func testThePresetsAreTheOnesOfTheSettingThatNameATime() throws {
        let titles = try context().evaluateScript("presetRows(env).map((row) => row.title + '|' + row['data.words']).join(',')")?.toString()

        XCTAssertEqual(titles, "5 minutes|5m,Tea|4m tea")
    }

    private func kept(after script: String) throws -> String? {
        let context = try context()
        context.evaluateScript("""
        var made = 1, kept = { 1: { left: "600" } }, input = { "openspot.item": "tea" }
        env.notify = async () => {}
        env.timer = {
          list: async () => Object.entries(kept).map(([id, one]) => `item=${id}\\nat=someday\\ninput.key=tea\\ninput.seconds=600\\ninput.left=${one.left}`).join("\\n\\n"),
          add: async (at, action, values) => { if (env.isFull) throw new Error("full"); kept[++made] = values },
          remove: async (id) => { if (!kept[id]) throw new Error("gone"); delete kept[id] },
        }
        var errors = []
        \(script)
        """)
        XCTAssertNil(context.exception)
        return context.evaluateScript("[...Object.values(kept).map((one) => one.left), ...errors].join(',')")?.toString()
    }

    func testPressesAtOnceEachActOnWhatTheOneBeforeLeft() throws {
        XCTAssertEqual(try kept(after: "handlers.extend(input, env); handlers.extend(input, env)"), "1200")
        XCTAssertEqual(try kept(after: "handlers.extend(input, env); handlers.cancel(input, env)"), "")
    }

    func testAChangeThatFailsKeepsTheTimer() throws {
        XCTAssertEqual(try kept(after: "env.isFull = true; handlers.extend(input, env).catch((error) => errors.push(error.message))"), "600,full")
    }
}
