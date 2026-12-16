import XCTest
@testable import OpenspotCore

final class PanelAlertTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1000)
    private let buttons = ["stop=Stop", "push=Push"]
    private let choice = "field=answer\ntype=choice\n\noption=merge\nparent=answer\ntitle=Merge\n"
    private let needed = "field=name\ntitle=Name\nrequired=true\n"
    private let comment = "field=comment\ntitle=Comment\n"
    private let chart = "number=tests\ntitle=Tests\nvalue=40\nmax=100\nvariant=bar\n"

    private func alert(
        _ title: String? = "Push?", detail: String? = nil, buttons: [String] = [], form: String? = nil, view: String? = nil, sender: String? = "Claude Code", time: String? = "10m", at now: Date? = nil
    ) throws -> PanelAlert {
        try PanelAlert(.init(title: title, detail: detail, buttons: buttons, form: form, view: view, sender: sender, time: time), at: now ?? start)
    }

    private func fault(of alert: @autoclosure () throws -> PanelAlert) -> String? {
        do {
            _ = try alert()
            return nil
        } catch {
            return (error as? SpotError)?.reason
        }
    }

    func testTheArgumentsGiveTheTitleTheDetailAndTheButtonsInOrder() throws {
        let asked = try alert("Push this branch?", detail: "3 commits", buttons: buttons)

        XCTAssertEqual(asked.sender, "Claude Code")
        XCTAssertEqual(asked.title, "Push this branch?")
        XCTAssertEqual(asked.detail, "3 commits")
        XCTAssertEqual(asked.buttons.map(\.id), ["stop", "push"])
        XCTAssertEqual(asked.buttons.map(\.title), ["Stop", "Push"])
        XCTAssertFalse(asked.opens)
        XCTAssertFalse(asked.isQuestion)
    }

    func testAButtonIsItsIdThenItsTitleOrOneWordForBoth() throws {
        let asked = try alert(buttons: ["OK", "x=a=b"])

        XCTAssertEqual(asked.buttons.map(\.id), ["OK", "x"])
        XCTAssertEqual(asked.buttons.map(\.title), ["OK", "a=b"])
    }

    func testAnAlertWithAChoiceOrARequiredFieldIsAQuestionAndOneWithAnOptionalFieldOnlyOpens() throws {
        let optional = try alert(buttons: buttons, form: comment)

        XCTAssertTrue(try alert(buttons: buttons, form: choice).isQuestion)
        XCTAssertTrue(try alert(buttons: buttons, form: needed).isQuestion)
        XCTAssertTrue(optional.opens)
        XCTAssertFalse(optional.isQuestion)
    }

    func testArgumentsThatCannotBeAnsweredOrDrawnAreAFault() {
        XCTAssertEqual(fault(of: try alert(nil, buttons: buttons)), "An alert needs a `--title`.")
        XCTAssertEqual(fault(of: try alert("")), "An alert needs a `--title`.")
        XCTAssertEqual(fault(of: try alert(form: comment)), "An alert with a field needs a button, which sends the answer.")
        XCTAssertEqual(fault(of: try alert(buttons: ["a", "b", "c", "d"])), "An alert takes up to 3 buttons.")
        XCTAssertEqual(fault(of: try alert(buttons: ["stop", "stop=No"])), "An alert names `stop` twice. Give each block its own name.")
        XCTAssertEqual(fault(of: try alert(buttons: ["=No"])), "An alert can't name a block ``.")
        XCTAssertEqual(fault(of: try alert(buttons: buttons, form: "field=button\n")), "A field of an alert can't be named `button`, which names the pressed button.")
        XCTAssertEqual(fault(of: try alert(buttons: buttons, form: "field=pick\ntype=choice\n")), "The field pick of an alert needs options.")
        XCTAssertEqual(fault(of: try alert(buttons: buttons, form: chart)), "`--form` can't hold the block `number=tests`. It takes `field`.")
        XCTAssertEqual(fault(of: try alert(buttons: buttons, view: chart)), "A `--view` holds its own buttons, such as a `button=ok` block, so leave out `--button`.")
        XCTAssertEqual(fault(of: try alert(view: "")), "`--view` holds no block.")
        XCTAssertEqual(fault(of: try alert(view: "item=cpu\ntitle=CPU\n")), "`--view` can't hold the block `item=cpu`. It takes `text`, `number`, `picture`, `box`, `button`.")
        XCTAssertEqual(fault(of: try alert(view: "button=go\ntitle=Go\naction=open https://a.com\n")), "The button go of an alert has no key `action`. It takes `title`, `icon`, `class`, `parent`.")
        XCTAssertEqual(fault(of: try alert(view: "text=a\nparent=b\nvalue=A\n")), "In `--view`, the part a names the parent b, which no part has.")
        XCTAssertEqual(fault(of: try alert(time: "2d")), "`--timeout` takes a time of up to 24 hours, such as `90s`, `10m` or `2h`: 2d")
    }

    func testAnAlertWithNoButtonsWaitsForNoAnswerAndStaysForADayUnlessItSetsATime() throws {
        let told = try alert(time: nil)
        let question = try alert(buttons: buttons, time: nil)

        XCTAssertFalse(told.waits)
        XCTAssertTrue(question.waits)
        XCTAssertEqual(told.due, start + 86_400)
        XCTAssertEqual(question.due, start + 3_600)
        XCTAssertEqual(try alert().due, start + 600)
    }

    func testAnAlertThatTakesThePlaceOfAnotherKeepsItsTimeLeftUnlessItSetsATimeOrChangesWhetherItWaits() throws {
        let old = try alert(buttons: buttons)
        let later = start + 60

        XCTAssertEqual(try alert(buttons: buttons, time: nil, at: later).taking(placeOf: old).due, start + 600)
        XCTAssertEqual(try alert(buttons: buttons, time: "5m", at: later).taking(placeOf: old).due, later + 300)
        XCTAssertEqual(try alert(time: nil, at: later).taking(placeOf: old).due, later + 86_400)
        XCTAssertEqual(try alert(at: later).taking(placeOf: old).id, old.id)
    }

    func testAChangeOfTheViewAloneAsksTheSame() throws {
        let view = chart + "\nbutton=go\ntitle=Go\n"
        let old = try alert(view: view)

        XCTAssertTrue(try alert(view: view.replacingOccurrences(of: "40", with: "50")).taking(placeOf: old).asksTheSame(as: old))
        XCTAssertFalse(try alert("Pull?", view: view).taking(placeOf: old).asksTheSame(as: old))
        XCTAssertFalse(try alert(view: view.replacingOccurrences(of: "Go", with: "Stop")).taking(placeOf: old).asksTheSame(as: old))
    }

    func testTheTimeLeftCountsDownInWholeMinutesThenHours() {
        XCTAssertEqual(HintWords.timeLeft(until: start + 600, at: start), "10 min left")
        XCTAssertEqual(HintWords.timeLeft(until: start + 600, at: start + 61), "9 min left")
        XCTAssertEqual(HintWords.timeLeft(until: start + 600, at: start + 599), "1 min left")
        XCTAssertEqual(HintWords.timeLeft(until: start + 7_200, at: start), "2 h left")
        XCTAssertEqual(HintWords.timeLeft(until: start + 7_200, at: start + 3_601), "60 min left")
    }

    private func height(_ alert: PanelAlert) -> CGFloat {
        alert.face.height(columns: SpotTokens.columns)
    }

    func testAnAlertWithNoViewDrawsInTheDefaultOneAsTallAsItsWords() throws {
        let short = try alert(sender: nil)
        let lines = try (1...3).map { try alert(detail: Array(repeating: "line", count: $0).joined(separator: "\n")) }
        let steps = zip(lines, lines.dropFirst()).map { height($1) - height($0) }

        XCTAssertFalse(short.face.isOwn)
        XCTAssertNil(short.face.tree.node("openspot.sender"))
        XCTAssertNil(try alert(buttons: buttons).face.tree.node("push"))
        XCTAssertEqual(steps[0], steps[1])
        XCTAssertLessThan(steps[0], SpotTokens.cell / 2)
        XCTAssertGreaterThan(height(try alert(buttons: buttons, sender: nil)), height(short))
    }

    func testAViewDrawsItsOwnBlocksAloneWithItsButtonsInIt() throws {
        let own = try alert(view: chart + "\nbox=row\nclass=flex-row\n\nbutton=go\nparent=row\nclass=grow\ntitle=Go\n")

        XCTAssertTrue(own.face.isOwn)
        XCTAssertNotNil(own.face.tree.node("tests"))
        XCTAssertEqual(own.face.tree.node("row")?.children, ["go"])
        XCTAssertNil(own.face.tree.node("openspot.title"))
        XCTAssertEqual(own.buttons.map(\.id), ["go"])
    }

    func testAViewIsAsTallAsItsBlocksUpToFourRows() throws {
        let heights = try ["h-20", "h-24", "h-96"].map { height(try alert(view: "box=a\nclass=\($0)\n")) }

        XCTAssertEqual(heights[1] - heights[0], 16)
        XCTAssertEqual(heights[2], SpotTokens.height(rows: 4))
        XCTAssertEqual(height(try alert(view: "box=a\nclass=h-1\n")), SpotTokens.cell)
    }

    func testOnlyTheMainButtonOfAQuestionHasAKey() throws {
        XCTAssertEqual(try alert(buttons: buttons, form: needed).buttons.map { $0.key?.label }, [nil, "⏎"])
    }

    func testAnAnswerPrintsThePressedButtonThenEachFilledField() throws {
        let asked = try alert(buttons: buttons, form: comment + "\nfield=tag\ntitle=Tag\n")

        XCTAssertEqual(asked.answer(pressing: "push", values: ["comment": "go\non", "tag": ""]), "button=push\ncomment=go\\non\n")
    }
}
