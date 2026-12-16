import XCTest
@testable import OpenspotCore

final class PanelAlertTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1000)
    private let choice = "field=answer\ntype=choice\n\noption=merge\nparent=answer\ntitle=Merge\n"
    private let needed = "field=name\ntitle=Name\nrequired=true\n"
    private let comment = "field=comment\ntitle=Comment\n"
    private let chart = "number=tests\ntitle=Tests\nvalue=40\nmax=100\nvariant=bar\n"

    private func alert(
        _ title: String? = "Push?", detail: String? = nil, icon: String? = nil, asks: Bool = false, form: String? = nil, view: String? = nil, sender: String? = "Claude Code", lasts: String? = "10m", at now: Date? = nil
    ) throws -> PanelAlert {
        try PanelAlert(.init(notice: .init(title: title, detail: detail, icon: icon, view: view, timeout: lasts), approve: asks ? "Push" : nil, reject: asks ? "Stop" : nil, form: form, sender: sender), at: now ?? start)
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
        let asked = try alert("Push this branch?", detail: "3 commits", asks: true)

        XCTAssertEqual(asked.sender, "Claude Code")
        XCTAssertEqual(asked.title, "Push this branch?")
        XCTAssertEqual(asked.detail, "3 commits")
        XCTAssertEqual(asked.buttons.map(\.id), ["reject", "approve"])
        XCTAssertEqual(asked.buttons.map(\.title), ["Stop", "Push"])
        XCTAssertFalse(asked.opens)
        XCTAssertFalse(asked.isQuestion)
    }

    func testAnAlertWithAChoiceOrARequiredFieldIsAQuestionAndOneWithAnOptionalFieldOnlyOpens() throws {
        let optional = try alert(asks: true, form: comment)

        XCTAssertTrue(try alert(asks: true, form: choice).isQuestion)
        XCTAssertTrue(try alert(asks: true, form: needed).isQuestion)
        XCTAssertTrue(optional.opens)
        XCTAssertFalse(optional.isQuestion)
    }

    func testArgumentsThatCannotBeAnsweredOrDrawnAreAFault() {
        XCTAssertEqual(fault(of: try alert(nil, asks: true)), "An alert needs a `--title`.")
        XCTAssertEqual(fault(of: try alert("")), "An alert needs a `--title`.")
        XCTAssertEqual(fault(of: try alert(form: comment)), "An alert with a `--form` needs `--approve`, or a button in its `--view`, which sends the answer.")
        XCTAssertEqual(fault(of: try alert(view: (1...4).map { "button=b\($0)\n" }.joined(separator: "\n"))), "An alert takes up to 3 buttons.")
        XCTAssertEqual(fault(of: try alert(view: "button=a\n\ntext=a\nvalue=A\n")), "An alert names `a` twice. Give each block its own name.")
        XCTAssertEqual(fault(of: try PanelAlert(.init(notice: .init(title: "Push?"), reject: "Stop"), at: start)), "An alert with `--reject` needs `--approve` too.")
        XCTAssertEqual(fault(of: try alert(view: "button=\ntitle=No\n")), "An alert can't name a block ``.")
        XCTAssertEqual(fault(of: try alert(asks: true, form: "field=button\n")), "A field of an alert can't be named `button`, which names the pressed button.")
        XCTAssertEqual(fault(of: try alert(asks: true, form: "field=pick\ntype=choice\n")), "The field pick of an alert needs options.")
        XCTAssertEqual(fault(of: try alert(asks: true, form: chart)), "`--form` can't hold the block `number=tests`. It takes `field`.")
        XCTAssertEqual(fault(of: try alert(asks: true, view: chart)), "A `--view` holds its own buttons, such as a `button=approve` block, so leave out `--approve` and `--reject`.")
        XCTAssertEqual(fault(of: try alert(view: "")), "`--view` holds no block.")
        XCTAssertEqual(fault(of: try alert(view: "item=cpu\ntitle=CPU\n")), "`--view` can't hold the block `item=cpu`. It takes `text`, `number`, `picture`, `box`, `button`.")
        XCTAssertEqual(fault(of: try alert(view: "button=go\ntitle=Go\naction=open https://a.com\n")), "The button go of an alert has no key `action`. It takes `title`, `icon`, `class`, `parent`.")
        XCTAssertEqual(fault(of: try alert(view: "text=a\nparent=b\nvalue=A\n")), "In `--view`, the part a names the parent b, which no part has.")
    }

    func testAnAlertWithNoButtonsWaitsForNoAnswerAndStaysForADayUnlessItSetsATime() throws {
        let told = try alert(lasts: nil)
        let question = try alert(asks: true, lasts: nil)

        XCTAssertFalse(told.waits)
        XCTAssertTrue(question.waits)
        XCTAssertEqual(told.due, start + 86_400)
        XCTAssertEqual(question.due, start + 3_600)
        XCTAssertEqual(try alert().due, start + 600)
    }

    func testAnAlertThatTakesThePlaceOfAnotherKeepsItsTimeLeftUnlessItSetsATimeOrChangesWhetherItWaits() throws {
        let old = try alert(asks: true)
        let later = start + 60

        XCTAssertEqual(try alert(asks: true, lasts: nil, at: later).taking(placeOf: old).due, start + 600)
        XCTAssertEqual(try alert(asks: true, lasts: "5m", at: later).taking(placeOf: old).due, later + 300)
        XCTAssertEqual(try alert(lasts: nil, at: later).taking(placeOf: old).due, later + 86_400)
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
        XCTAssertNil(try alert(asks: true).face.tree.node("approve"))
        XCTAssertEqual(steps[0], steps[1])
        XCTAssertLessThan(steps[0], SpotTokens.cell / 2)
        XCTAssertGreaterThan(height(try alert(asks: true, sender: nil)), height(short))
    }

    func testTheDefaultViewDrawsAnIconBesideItsWords() throws {
        let plain = try alert()
        let drawn = try alert(icon: "hammer")

        XCTAssertNil(plain.face.tree.node("openspot.icon"))
        XCTAssertEqual(drawn.face.tree.node("openspot.icon")?.icon, .symbol("hammer"))
        XCTAssertEqual(drawn.face.tree.faults, [])
        XCTAssertEqual(height(drawn), height(plain))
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

    func testAnAlertGivesItsTreeTheRoomThatItsHeightCounts() throws {
        for alert in [try alert(detail: "3 commits"), try alert(view: "box=a\nclass=h-24\n")] {
            let padded = alert.face.tree.style.padded(by: alert.face.padding).insets
            let width = SpotTokens.width(columns: SpotTokens.columns) - padded.width
            let content = try XCTUnwrap(alert.face.tree.height(in: width, variants: Style.Variant.card(AlertFace.size(columns: SpotTokens.columns))))

            XCTAssertEqual(height(alert), content + padded.height)
        }
        XCTAssertEqual(try alert(asks: true).face.padding[.bottom], .points(0))
    }

    func testOnlyTheMainButtonOfAQuestionHasAKey() throws {
        XCTAssertEqual(try alert(asks: true, form: needed).buttons.map { $0.key?.label }, [nil, "⏎"])
    }

    func testAnAnswerPrintsThePressedButtonThenEachFilledField() throws {
        let asked = try alert(asks: true, form: comment + "\nfield=tag\ntitle=Tag\n")

        XCTAssertEqual(asked.answer(pressing: "approve", values: ["comment": "go\non", "tag": ""]), "button=approve\ncomment=go\\non\n")
    }
}
