import JavaScriptCore
import XCTest
@testable import OpenspotCore

final class WordsSpotTests: XCTestCase {
    private func context() throws -> JSContext {
        let context = try XCTUnwrap(JSContext())
        context.evaluateScript("""
        var openspot = { \(SpotScript.blocks) }
        var disk = null, cache = {}, copied = "", toasts = []
        var env = {
          settings: { cadence: "1, 2, 4, 8, 16", fresh: 10, batch: 5, later: "1 hour" },
          file: {
            read: async () => { if (disk === null) throw Object.assign(new Error("missing"), { cause: 1 }); return disk },
            write: async (path, { stdin }) => { disk = stdin },
          },
          cache: { get: async (key) => (key in cache ? { value: cache[key], age: 0 } : null), set: async (key, value) => { cache[key] = String(value) } },
          clipboard: { copy: async (_, { stdin }) => { copied = stdin } },
          notify: async (text) => { toasts.push(text) },
        }
        var day = (number, hour = 12) => new Date(2026, 11, number, hour)
        var word = (id, more = {}) => ({ id, deck: "Spanish", front: id, back: id + "-back", example: "", ...more })
        var one = (id, more) => new Word(word(id, more))
        var keys = (sides) => sides.map((side) => side.key)
        var show = (value) => { shown = JSON.stringify(value) }, shown = ""
        """)
        try SpotScript.load("words", into: context)
        return context
    }

    private func result(_ script: String, in given: JSContext? = nil) throws -> String {
        let context = try given ?? context()
        context.evaluateScript("shown = ''; (async () => { \(script) })().catch((error) => { shown = 'error: ' + error.message })")
        XCTAssertNil(context.exception, "\(context.exception!)")
        return try XCTUnwrap(context.evaluateScript("shown")?.toString())
    }

    func testAKnownWordClimbsTheBoxesAndAForgottenOneGoesBackToTheFirst() throws {
        let steps = """
        const sol = one("sol"), { front } = sol.sides, log = []
        const steps = cadence("1, 2, 4, 8, 16")
        const press = (knew, on) => { sol.take(front, knew, day(on), steps); log.push([front.box, front.due]) }
        press(false, 1); press(true, 2); press(true, 4); press(false, 8); press(true, 9)
        show(log)
        """

        XCTAssertEqual(try result(steps), #"[[1,"2026-12-02"],[2,"2026-12-04"],[3,"2026-12-08"],[1,"2026-12-09"],[2,"2026-12-11"]]"#)
    }

    func testAWordIsLearnedOnceBothDirectionsLeaveTheLastBox() throws {
        let steps = """
        const sol = one("sol"), log = []
        const steps = [1, 2]
        for (const [side, on] of [["front", 1], ["front", 3], ["back", 4], ["back", 6]]) { log.push(sol.state); sol.take(sol.sides[side], true, day(on), steps) }
        log.push(sol.state)
        show(log)
        """

        XCTAssertEqual(try result(steps), #"["new","learning","learning","learning","learned"]"#)
    }

    func testTheReverseStartsTheDayAfterTheWordReachesTheThirdBox() throws {
        let steps = """
        const book = new Book([word("sol")]), [sol] = book.words, log = []
        for (const on of [1, 3]) { sol.take(sol.sides.front, true, day(on), [1, 2, 4, 8, 16]); log.push(sol.sides.back.due ?? "none") }
        show([...log, book.due(day(3), env.settings).length, keys(book.due(day(4), env.settings))])
        """

        XCTAssertEqual(try result(steps), #"["none","2026-12-04",0,["sol.back"]]"#)
    }

    func testAReviewLateAtNightComesBackByTheDayNotTheHour() throws {
        let script = """
        const book = new Book([word("sol")]), [sol] = book.words
        sol.take(sol.sides.front, false, day(1, 23), [1, 2])
        show([book.due(day(1, 23), env.settings).length, book.due(day(2, 1), env.settings).length])
        """

        XCTAssertEqual(try result(script), "[0,1]")
    }

    func testAShorterCadenceMovesAWordToItsLastBoxAndAWrongOneIsTheDefault() throws {
        let script = """
        const high = (knew) => { const { front } = one("sol", { sides: { front: { box: 5, due: "2026-12-01" } } }).sides; front.take(knew, day(1), [1, 2]); return front }
        show([high(false).box, high(true).isLearned, cadence("3 6"), cadence("soon, 0, -2"), cadence(undefined)])
        """

        XCTAssertEqual(try result(script), "[1,true,[3,6],[1,2,4,8,16],[1,2,4,8,16]]")
    }

    func testOldWordsComeBeforeNewOnesAndNewOnesStopAtTheirDailyLimit() throws {
        let script = """
        const old = word("old", { sides: { front: { box: 1, due: "2026-12-01", answers: [{ at: day(1).toISOString(), knew: false }] } } })
        const today = word("today", { sides: { front: { box: 1, due: "2026-12-04", answers: [{ at: day(3).toISOString(), knew: false }] } } })
        const book = new Book([word("a"), word("b"), word("c"), old, today])
        show([keys(book.due(day(3), { fresh: 3 })), keys(book.due(day(3), { fresh: 0 }))])
        """

        XCTAssertEqual(try result(script), #"[["old.front","a.front","b.front"],["old.front"]]"#)
    }

    func testOneWordNeverAsksBothDirectionsInOneOpen() throws {
        let script = """
        const both = word("sol", { sides: { front: { box: 3, due: "2026-12-02", answers: [] }, back: { box: 1, due: "2026-12-01", answers: [] } } })
        show(keys(new Book([both]).due(day(3), env.settings)))
        """

        XCTAssertEqual(try result(script), #"["sol.back"]"#)
    }

    func testAddTakesOneWordOrManyAndSkipsWhatTheDeckHas() throws {
        let context = try context()

        XCTAssertEqual(try result("show(await handlers.add({ front: ' la  cuchara ', back: 'the spoon', deck: 'Spanish' }, env))", in: context), #"{"added":1,"skipped":0}"#)
        XCTAssertEqual(try result(#"show(await handlers.add({ words: "La Cuchara | spoon\n\nel vaso | the glass | Un vaso.\nel vaso | glass" }, env))"#, in: context), #"{"added":1,"skipped":2}"#)
        XCTAssertEqual(try result("show(await handlers.add({ front: 'la cuchara', back: 'spoon', deck: 'Catalan' }, env))", in: context), #"{"added":1,"skipped":0}"#)
        XCTAssertEqual(try result("show(JSON.parse(disk).words.map((one) => [one.deck, one.front, one.back, one.example].join('/')))", in: context), #"["Spanish/la cuchara/the spoon/","Spanish/el vaso/the glass/Un vaso.","Catalan/la cuchara/spoon/"]"#)
    }

    func testALineWithNoTranslationAddsNothingAndSaysWhichOne() throws {
        let context = try context()

        XCTAssertEqual(try result(#"await handlers.add({ words: "el vaso | the glass\nla cuchara" }, env)"#, in: context), "error: Line 2 needs a word and its translation, such as la cuchara | the spoon.")
        XCTAssertEqual(try result("show(disk)", in: context), "null")
    }

    func testAgentsListChangeAndRemoveAWordAndAChangeKeepsItsProgress() throws {
        let context = try context()
        _ = try result("const sol = one('sol'); sol.take(sol.sides.front, false, day(1), [1]); disk = JSON.stringify({ words: [sol, word('mar')] })", in: context)

        XCTAssertEqual(try result("show(await handlers.list({}, env))", in: context), #"{"words":["sol | Spanish | sol | sol-back | learning","mar | Spanish | mar | mar-back | new"]}"#)
        XCTAssertEqual(try result("await handlers.change({ id: 'sol', back: 'the sun' }, env); show(JSON.parse(disk).words[0])", in: context).contains(#""back":"the sun","example":"","sides":{"front":{"box":1"#), true)
        XCTAssertEqual(try result("await handlers.change({ id: 'sol', front: 'MAR' }, env)", in: context), "error: Spanish already has MAR.")
        XCTAssertEqual(try result("await handlers.remove({ id: 'sol' }, env); show((await handlers.list({ deck: 'spanish' }, env)).words.length)", in: context), "1")
        XCTAssertEqual(try result("await handlers.remove({ id: 'sol' }, env)", in: context), "error: No word has the id sol.")
    }

    func testAFileThatCannotBeReadIsNeverWrittenOver() throws {
        let context = try context()

        XCTAssertTrue(try result("disk = '{ broken'; await handlers.add({ front: 'a', back: 'b' }, env)", in: context).hasPrefix("error: "))
        XCTAssertEqual(try result("show(disk)", in: context), #""{ broken""#)
        XCTAssertEqual(try result("env.file.read = async () => { throw Object.assign(new Error('no answer'), { cause: 3 }) }; await handlers.add({ front: 'a', back: 'b' }, env)", in: context), "error: no answer")
        XCTAssertEqual(try result("show(disk)", in: context), #""{ broken""#)
    }

    func testAnOpenShowsUpToTheBatchAndAnAnswerCountsOnlyOnceItShows() throws {
        let context = try context()
        let pages = "const pages = async (input) => (await handlers.show(input, env)).find((one) => one.box === 'due')?.children.map((one) => one.box) ?? []\n"
        _ = try result("env.settings.batch = 2; disk = JSON.stringify({ words: [word('a'), word('b'), word('c')] })", in: context)

        XCTAssertEqual(try result(pages + "show(await pages({ 'openspot.event': 'openspot.panel.open' }))", in: context), #"["a.front","b.front"]"#)
        XCTAssertEqual(try result(pages + "await handlers.knew({ 'openspot.item.data.side': 'a.front' }, env); show(await pages({}))", in: context), #"["a.front","b.front"]"#)
        XCTAssertEqual(try result(pages + "const press = { 'openspot.item.data.side': 'a.front' }; await handlers.reveal(press, env); await Promise.all([handlers.knew(press, env), handlers.knew(press, env)]); show([await pages({}), JSON.parse(disk).words[0].sides.front.answers.length])", in: context), #"[["b.front"],1]"#)
        XCTAssertEqual(try result(pages + "show(await pages({ 'openspot.event': 'openspot.panel.open' }))", in: context), #"["b.front","c.front"]"#)
    }

    func testLaterHidesTheCardUntilItsTime() throws {
        let context = try context()
        let open = "const count = async () => (await handlers.show({ 'openspot.event': 'openspot.panel.open' }, env)).filter((one) => one.box === 'due').length\n"
        _ = try result("disk = JSON.stringify({ words: [word('a')] })", in: context)

        XCTAssertEqual(try result(open + "const log = [await count()]; await handlers.later({}, env); log.push(await count()); cache.later = String(Date.now() - 1); log.push(await count()); show(log)", in: context), "[1,0,1]")
        XCTAssertEqual(try result("show([laterEnd('3 hours', day(1, 9)), laterEnd('Tomorrow', day(1, 9))].map((time) => time - day(1, 9).getTime()).map((ms) => ms / 3600000))", in: context), "[3,15]")
    }

    func testTheAnswerAndItsExampleShowOnlyOnceRevealedInEachDirection() throws {
        let script = """
        const { sides } = one("la cuchara", { back: "the spoon", example: "Una cuchara." })
        const values = (side, isShown) => sidePage({ side: sides[side], isShown }, false).children[0].children.map((part) => part.value)
        show([values("front", false), values("front", true), values("back", false), values("back", true)])
        """

        XCTAssertEqual(try result(script), #"[["la cuchara"],["la cuchara","the spoon","Una cuchara."],["the spoon"],["the spoon","la cuchara","Una cuchara."]]"#)
    }

    func testTheListGroupsWordsByStateAndSaysWhenEachComesBack() throws {
        let script = """
        const due = (id, on) => one(id, { sides: { front: { box: 1, due: on } } })
        const list = wordList([one("n"), due("a", "2026-12-05"), due("b", "2026-12-02"), due("c", "2026-12-01")], false, day(1))
        show(list.children.filter((one) => !one.button).flatMap((one) => one.text ? [one.value] : one.children.map((item) => item.detail)))
        """

        XCTAssertEqual(try result(script), #"["New · 1","n-back","Learning · 3","c-back · Today","b-back · Tomorrow","a-back · In 4 days"]"#)
    }

    func testStartOverBringsAWordBackTodayInTheFirstBoxAndKeepsItsAnswers() throws {
        let context = try context()
        let script = """
        const done = { box: 5, isLearned: true, answers: [{ at: day(1).toISOString(), knew: true }] }
        disk = JSON.stringify({ words: [word("sol", { sides: { front: done, back: done } })] })
        await handlers.restart({ "openspot.item": "sol" }, env)
        const book = new Book(JSON.parse(disk).words), [sol] = book.words, { front, back } = sol.sides, now = new Date()
        const log = [sol.state, front.box, front.due === dayOf(now), front.answers.length, keys(book.due(now, env.settings))]
        for (const _ of [1, 2]) sol.take(front, true, now, [1, 2, 4])
        show([...log, back.due === dayOf(now, 1), back.answers.length])
        """

        XCTAssertEqual(try result(script, in: context), #"["learning",1,true,1,["sol.front"],true,1]"#)
    }

    func testAPersonEditsAndRemovesTheSelectedWord() throws {
        let context = try context()
        _ = try result("const sol = one('sol'); sol.take(sol.sides.front, false, day(1), [1]); disk = JSON.stringify({ words: [sol, word('mar')] })", in: context)

        XCTAssertEqual(try result("const form = await handlers.press({ 'openspot.item': 'sol' }, env); show([form[0].form, ...form.slice(1).map((one) => one.value)])", in: context), #"["change","sol","sol-back","","deck:Spanish"]"#)
        XCTAssertEqual(try result("await handlers.change({ 'openspot.item': 'sol', front: 'sol', back: 'the sun', example: 'Hace sol.', into: 'deck:Spanish' }, env); const sol = JSON.parse(disk).words[0]; show([sol.back, sol.example, sol.deck, sol.sides.front.box])", in: context), #"["the sun","Hace sol.","Spanish",1]"#)
        XCTAssertEqual(try result("await handlers.remove({ 'openspot.item': 'sol' }, env); show(JSON.parse(disk).words.map((one) => one.id))", in: context), #"["mar"]"#)
    }

    func testANewDeckAsksForItsNameAndThenKeepsTheWordInIt() throws {
        let context = try context()
        _ = try result("disk = JSON.stringify({ words: [word('sol')] })", in: context)

        XCTAssertEqual(try result("const form = await handlers.save({ front: 'gat', back: 'cat', example: '', into: 'new' }, env); show([form.map((one) => one.form ?? one.field), JSON.parse(disk).words.length])", in: context), #"[["save","named"],1]"#)
        XCTAssertEqual(try result("await handlers.save({ named: 'Catalan' }, env); show(JSON.parse(disk).words.map((one) => one.deck + '/' + one.front + '/' + one.back))", in: context), #"["Spanish/sol/sol-back","Catalan/gat/cat"]"#)
        XCTAssertEqual(try result("await handlers.change({ 'openspot.item': 'sol', front: 'sol', back: 'sun', into: 'new' }, env); await handlers.change({ 'openspot.item': 'sol', named: 'catalan' }, env); show(JSON.parse(disk).words.map((one) => one.deck + '/' + one.back))", in: context), #"["Catalan/sun","Catalan/cat"]"#)
    }

    func testTheDeckMenuFiltersTheListAndNotTheCardOnceThereAreTwoDecks() throws {
        let context = try context()
        let look = "const look = async (event) => { const all = await handlers.show({ 'openspot.event': event }, env); return [all.find((one) => one.field === 'filter')?.value ?? 'none', all.find((one) => one.box === 'words').children.flatMap((one) => (one.children ?? []).map((item) => item.item)), all.find((one) => one.box === 'due').children.length] }\n"
        _ = try result("disk = JSON.stringify({ words: [word('sol')] })", in: context)

        XCTAssertEqual(try result(look + "show(await look('openspot.panel.open'))", in: context), #"["none",["sol"],1]"#)
        _ = try result("await handlers.add({ front: 'gat', back: 'cat', deck: 'Catalan' }, env); disk = disk.replace(/\"id\": \"m[^\"]*\"/, '\"id\": \"gat\"')", in: context)
        XCTAssertEqual(try result(look + "show(await look('openspot.panel.open'))", in: context), #"["all",["sol","gat"],2]"#)
        XCTAssertEqual(try result(look + "await handlers.filter({ 'openspot.value': 'deck:Catalan' }, env); show(await look('openspot.panel.open'))", in: context), #"["deck:Catalan",["gat"],2]"#)
        XCTAssertEqual(try result("show((await handlers.add({}, env)).find((one) => one.field === 'into').value)", in: context), #""deck:Catalan""#)
        XCTAssertEqual(try result(look + "await handlers.remove({ 'openspot.item': 'gat' }, env); show(await look('openspot.panel.open'))", in: context), #"["none",["sol"],1]"#)
    }
}
