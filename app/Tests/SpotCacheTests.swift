import XCTest
@testable import OpenspotCore

@MainActor
final class SpotCacheTests: SpotRunsCase {
    private var cache: SpotCache {
        runs.cache
    }

    override func setUp() async throws {
        try await super.setUp()
        listen(CommandAPI(mac: Mac(), places: .test(["OPENSPOT_CONFIG": folder.appendingPathComponent("config").path]), runs: runs))
    }

    private func inline(toml: String, _ body: String) throws -> SpotRun {
        let url = folder.spotFile("script", extension: "js")
        try "\(body)\n".writeInline(to: url, toml: toml)
        return try sheet()
    }

    private func filling(_ age: String = "1d") throws -> SpotRun {
        try inline(toml: "[on]\nsearch = true\n\"openspot.cache.rates\" = '\(age)'", """
        export default {
          async search({ "openspot.query": text }, env) {
            const rates = await env.cache.get("rates")
            return `item=${text}\\ntitle=${rates ? rates.value : "loading"}\\n`
          },
          async "openspot.cache.rates"(_, env) {
            const fills = await env.cache.get("fills")
            await env.cache.set("fills", String(Number(fills ? fills.value : "0") + 1))
            await env.cache.set("rates", "fresh")
          },
        }
        """)
    }

    func testAKeptValueAnswersInTheTurnOfTheKeyWithItsAge() async throws {
        try cache.keep("kept", as: "rates", of: "script", at: time.addingTimeInterval(-90))
        let sheet = try inline(toml: "[on]\nsearch = true", """
        export default {
          async search({ "openspot.query": text }, env) {
            const rates = await env.cache.get("rates")
            return `item=${text}\\ntitle=${rates.value}\\ndetail=${rates.age}\\n`
          },
        }
        """)
        sheet.answer("1")
        try await wait("the loaded script") { sheet.answers.map(\.run) == ["1"] }

        sheet.answer("7")

        XCTAssertEqual(sheet.answers.first?.title, "kept")
        XCTAssertTrue((90..<100).contains(Int(sheet.answers.first?.subtitle ?? "") ?? 0), sheet.answers.first?.subtitle ?? "")
    }

    func testAGetAndASetArePromisesAndASetThatFailsRejectsWithItsFailure() async throws {
        let sheet = try inline(toml: "[on]\nsearch = true", """
        export default {
          async search({ "openspot.query": text }, env) {
            const read = env.cache.get("missing")
            const kept = env.cache.set("seen", 7)
            const refused = await env.cache.set("../seen", "x").then(() => "kept", (error) => error instanceof Error ? error.message : "no error")
            return [{ item: text, title: `${read instanceof Promise} ${await read} ${kept instanceof Promise} ${await kept}`, detail: refused }]
          },
        }
        """)

        sheet.answer("1")

        try await wait("the answer") { sheet.answers.map(\.run) == ["1"] }
        XCTAssertEqual(sheet.answers.first?.title, "true null true undefined")
        XCTAssertEqual(sheet.answers.first?.subtitle, "A cache name takes letters, digits, -, _ and ., such as rates: ../seen.")
        XCTAssertEqual(cache.read("seen", of: "script")?.value, "7")
    }

    func testAMissingValueRunsItsFillerOnceAndTheSetAsksTheSpotAgain() async throws {
        let sheet = try filling()

        sheet.answer("1")
        sheet.answer("12")

        try await wait("the answer after the fill") { sheet.answers.first?.title == "fresh" && sheet.answers.map(\.run) == ["12"] }
        try await wait("the end of each call") { sheet.calls.isEmpty }
        XCTAssertEqual(cache.read("fills", of: "script")?.value, "1")
    }

    func testAValueOlderThanItsAgeRunsTheFillerAndAYoungerOneDoesNot() async throws {
        try cache.keep("old", as: "rates", of: "script", at: time.addingTimeInterval(-2 * 86_400))
        let sheet = try filling()

        sheet.answer("1")

        try await wait("the answer after the fill") { sheet.answers.first?.title == "fresh" }
        sheet.answer("2")
        try await wait("the next answer") { sheet.answers.map(\.run) == ["2"] }
        try await wait("the end of each call") { sheet.calls.isEmpty }
        XCTAssertEqual(cache.read("fills", of: "script")?.value, "1")
    }

    func testASetOfTheSameValueAsksTheSpotNothingAgain() async throws {
        let sheet = try inline(toml: "[on]\nsearch = true", """
        let searches = 0
        export default {
          async search({ "openspot.query": text }, env) {
            searches += 1
            await env.cache.set("seen", "same")
            return `item=${text}\\ntitle=${searches}\\n`
          },
        }
        """)

        sheet.answer("1")

        try await wait("the answer") { sheet.answers.map(\.run) == ["1"] }
        try await wait("the end of each call") { sheet.calls.isEmpty }
        XCTAssertLessThanOrEqual(Int(sheet.answers.first?.title ?? "") ?? 99, 2)
    }

    func testASetShowsTheOpenSheetAgain() async throws {
        let sheet = try inline(toml: "\(TestSpot.sheet)", """
        export default {
          async show(_, env) {
            const word = await env.cache.get("word")
            return `item=word\\ntitle=${word ? word.value : "none"}\\n`
          },
        }
        """)
        runs.panelOpened()
        sheet.open {}
        try await wait("the first sheet") { sheet.list.all.first?.title == "none" }

        try SpotEnv(spot: sheet.spot, cache: cache, runs: runs, clock: clock.value).keep("new", as: "word")

        try await wait("the sheet after the set") { sheet.list.all.first?.title == "new" }
    }

    func testASetShowsTheCardOnTheOpenPanelAgain() async throws {
        let card = try inline(toml: "places = ['card']\n[on]\n\"openspot.panel.open\" = true", """
        export default {
          async show(_, env) {
            const word = await env.cache.get("word")
            return [{ frame: "", class: "gap-inner" }, { text: "word", value: word ? word.value : "none" }]
          },
        }
        """)
        runs.take(panel: ["script"])
        runs.panelOpened()
        try await wait("the first card") { card.state.face.node("word")?.block.value("value") == "none" }

        try SpotEnv(spot: card.spot, cache: cache, runs: runs, clock: clock.value).keep("new", as: "word")

        try await wait("the card after the set") { card.state.face.node("word")?.block.value("value") == "new" }
    }

    func testASetShowsAFloatingCardAgain() async throws {
        let card = try inline(toml: "places = ['card']\n[on]\n\"openspot.panel.open\" = true", """
        export default {
          async show(_, env) {
            const word = await env.cache.get("word")
            return [{ frame: "", class: "gap-inner" }, { text: "word", value: word ? word.value : "none" }]
          },
        }
        """)
        runs.float("script")
        try await wait("the first card") { card.state.face.node("word")?.block.value("value") == "none" }

        try SpotEnv(spot: card.spot, cache: cache, runs: runs, clock: clock.value).keep("new", as: "word")

        try await wait("the card after the set") { card.state.face.node("word")?.block.value("value") == "new" }
    }

    func testTheAgeOfAKeptValueAndItsFillComeFromTheClockOfTheRuns() throws {
        let spot = try filling("1m").spot
        let env = SpotEnv(spot: spot, cache: cache, clock: clock.value)
        try env.keep("kept", as: "rates")

        clock.advance(by: 30)

        XCTAssertEqual(env.read("rates"), SpotEnv.Kept(value: "kept", age: 30))
    }

    func testACacheKeeps16MegabytesAtMostForEachSpot() throws {
        try cache.keep(String(repeating: "a", count: SpotCache.byteLimit - 10), as: "big", of: "one")

        XCTAssertThrowsError(try cache.keep(String(repeating: "b", count: 11), as: "more", of: "one"))
        XCTAssertNoThrow(try cache.keep(String(repeating: "b", count: 10), as: "more", of: "one"))
        XCTAssertNoThrow(try cache.keep(String(repeating: "c", count: 11), as: "more", of: "other"))
    }

    func testANameWithASlashIsRefused() {
        XCTAssertThrowsError(try cache.keep("x", as: "../rates", of: "one"))
    }

    func testAMemoryWarningDropsTheKeptCopiesAndTheNextReadTakesTheDisk() throws {
        let cache = SpotCache(folder: folder.appendingPathComponent("cache"))
        try cache.keep("first", as: "rates", of: "one")
        try "second".write(to: folder.appendingPathComponent("cache/one/rates"), atomically: true, encoding: .utf8)
        XCTAssertEqual(cache.read("rates", of: "one")?.value, "first")

        cache.dropMemory()

        XCTAssertEqual(cache.read("rates", of: "one")?.value, "second")
    }

    func testTheOnTableTakesAnAgeForEachCache() throws {
        let manifest = { (on: String) in try Manifest.test("[on]\n\(on)", main: "script.js") }

        XCTAssertEqual(try manifest("\"openspot.cache.rates\" = '1d'\n\"openspot.cache.news\" = '30m'\n").triggers.fills, ["rates": 86_400, "news": 1_800])
        XCTAssertThrowsError(try manifest("\"openspot.cache.rates\" = 'soon'\n"))
        XCTAssertThrowsError(try manifest("\"openspot.cache.rates\" = true\n"))
    }

    func testAWriteThatFailsSaysWhyAndNotThatTheCacheIsFull() async throws {
        try Data().write(to: folder.appendingPathComponent("file"))
        runs.quit()
        runs = SpotRuns(environment: environment, clock: clock.value, stopPause: 0.2, cache: SpotCache(folder: folder.appendingPathComponent("file")))
        listen(CommandAPI(mac: Mac(), places: .test(["OPENSPOT_CONFIG": folder.appendingPathComponent("config").path]), runs: runs))
        _ = try inline(toml: "", """
        export default {
          async save(input, env) {
            try { await env.cache.set("rates", "1") } catch (error) { return `text=said\\nvalue=${error.message}\\n` }
            return "text=said\\nvalue=kept\\n"
          },
        }
        """)
        let spot = try XCTUnwrap(try scanned().scripts.first)

        let said = TextBlock.blocks(in: try await runs.answer(of: spot, "save", limit: 60)).first?.value("value") ?? ""
        let request = CommandRequest(arguments: ["cache", "set", "rates"], folder: folder.path, caller: runs.callers.issue(for: spot))
        let answer = await (try XCTUnwrap(runs.api?.work(for: request, stdin: DataStream(Data("1".utf8)))))()

        for line in [said + "\n", answer.errors] {
            XCTAssertTrue(line.hasPrefix("Openspot can't keep `rates` for Script: "), line)
            XCTAssertFalse(line.contains("16 MB"), line)
        }
        XCTAssertEqual(answer.code, 1)
    }
}
