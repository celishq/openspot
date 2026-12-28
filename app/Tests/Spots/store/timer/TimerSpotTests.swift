import JavaScriptCore
import XCTest
@testable import OpenspotCore

final class TimerSpotTests: XCTestCase {
    private func context() throws -> JSContext {
        let context = try XCTUnwrap(JSContext())
        let dateRead: @convention(block) (String) -> String = { line in
            DateCall.blocks(of: line, now: Date(timeIntervalSince1970: 1_798_122_000), zone: .gmt, languages: ["en"], locale: Locale(identifier: "en_GB"))
        }
        context.setObject(dateRead, forKeyedSubscript: "dateRead" as NSString)
        context.evaluateScript("""
        var now = new Date("2026-12-24T14:20:00Z").getTime()
        var reads = { "15:30": "2026-12-24T15:30:00Z", "13:00": "2026-12-24T13:00:00Z", "5:00": "2026-12-24T17:00:00Z", "2:00": "2026-12-24T14:00:00Z" }
        var env = {
          locale: "en-GB", settings: { presets: "5m, 4m tea, nonsense, 25h" },
          date: { read: async (_, { stdin }) => stdin.split("\\n").map((line) => reads[line] ? `words=${line}\\nitem=x\\ntime=true\\nat=${reads[line]}\\n` : dateRead(line)).join("\\n") },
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
            ("90 sec. eggs", "90 Eggs"), ("30 seconds; tea", "30 Tea"), ("10m!", "600"), ("10m: tea", "600 Tea"), ("tea (10m)", "600 Tea"), ("set a timer for 10 minutes.", "600"),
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
        let context = try context()
        context.evaluateScript("var titles; presets(env).then((all) => { titles = all.map(presetRow).map((row) => row.title + '|' + row['data.words']).join(',') })")

        XCTAssertEqual(context.evaluateScript("titles")?.toString(), "5 minutes|5m,Tea|4m tea")
    }

    func testTypingFindsEveryPresetAndTheTilesTakeTheNineKeys() throws {
        let context = try context()
        context.evaluateScript("""
        env.settings.presets = Array.from({ length: 12 }, (_, index) => `${index + 1}m p${index + 1}`).join(", ")
        env.timer = { list: async () => "" }
        var typed, tiles
        page(env, "p12").then((blocks) => { typed = blocks.at(-1).children.map((row) => row.title).join() })
        page(env).then((blocks) => { tiles = blocks.at(-1).children.length })
        """)

        XCTAssertEqual(context.evaluateScript("typed")?.toString(), "P12")
        XCTAssertEqual(context.evaluateScript("tiles")?.toInt32(), 9)
    }

    func testAPresetTileShowsOneNumberAndItsNameOrUnit() throws {
        let context = try context()
        context.evaluateScript("env.settings.presets = '5m, 4m tea, 90s, 2h, 45s'; var tiles; presets(env).then((all) => { tiles = presetTiles('card', all, 1).map((tile) => [tile.shortcut, ...tile.children.slice(0, 2).map((part) => part.value)].join(' ')) })")

        XCTAssertEqual(context.evaluateScript("tiles")?.toArray() as? [String], ["cmd+1 5 min", "cmd+2 4 Tea", "cmd+3 1:30 min", "cmd+4 2 hr", "cmd+5 45 sec"])
    }

    private func kept(after script: String) throws -> String? {
        let context = try context()
        context.evaluateScript("""
        var kept = { tea: { left: "600" } }, input = { "openspot.item": "tea" }
        env.notify = async () => {}
        env.timer = {
          list: async () => Object.entries(kept).map(([id, one]) => `item=${id}\\nat=someday\\ninput.seconds=600\\ninput.left=${one.left}`).join("\\n\\n"),
          add: async (at, action, values, { id }) => { if (env.isFull) throw new Error("full"); kept[id] = values },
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
        XCTAssertEqual(try kept(after: "handlers.extend(input, env); handlers.stop(input, env)"), "")
    }

    func testAChangeThatFailsKeepsTheTimer() throws {
        XCTAssertEqual(try kept(after: "env.isFull = true; handlers.extend(input, env).catch((error) => errors.push(error.message))"), "600,full")
    }

    func testATimerThatEndsPlaysTheSoundAndStaysTenMinutes() throws {
        let context = try context()
        context.evaluateScript("""
        var said
        env.notify = async (words, options) => { said = [words, options.sound, options.timeout].join("|") }
        env.timer = { list: async () => "" }
        handlers.ring({ id: "tea", name: "Tea", seconds: "600", end: new Date(Date.now()).toISOString() }, env)
        """)

        XCTAssertNil(context.exception)
        XCTAssertEqual(context.evaluateScript("said")?.toString(), "Tea is done.|default|10m")
    }
}
