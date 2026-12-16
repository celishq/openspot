import XCTest
@testable import OpenspotCore

final class PanelAlertTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1000)

    private func alert(_ frame: String, sender: String? = "Claude Code", time: String? = "10m") throws -> PanelAlert {
        try PanelAlert(frame: frame, sender: sender, time: time, at: start)
    }

    private func fault(_ frame: String) -> String? {
        do {
            _ = try alert(frame)
            return nil
        } catch {
            return (error as? SpotError)?.reason
        }
    }

    private let buttons = "\nbutton=stop\ntitle=Stop\n\nbutton=push\ntitle=Push\n"

    func testAFrameGivesTheTitleTheDetailAndTheButtonsInOrder() throws {
        let asked = try alert("frame=\ntitle=Push this branch?\ndetail=3 commits\n" + buttons)

        XCTAssertEqual(asked.sender, "Claude Code")
        XCTAssertEqual(asked.title, "Push this branch?")
        XCTAssertEqual(asked.detail, "3 commits")
        XCTAssertEqual(asked.buttons.map(\.id), ["stop", "push"])
        XCTAssertEqual(asked.buttons.map(\.title), ["Stop", "Push"])
        XCTAssertFalse(asked.opens)
        XCTAssertFalse(asked.isQuestion)
    }

    func testAnAlertWithAChoiceOrARequiredFieldIsAQuestionAndOneWithAnOptionalFieldOnlyOpens() throws {
        let choice = try alert("frame=\ntitle=Keep?\n\nfield=answer\ntype=choice\n\noption=merge\nparent=answer\ntitle=Merge\n" + buttons)
        let needed = try alert("frame=\ntitle=Name?\n\nfield=name\ntitle=Name\nrequired=true\n" + buttons)
        let optional = try alert("frame=\ntitle=Push?\n\nfield=note\ntitle=Note\n" + buttons)

        XCTAssertTrue(choice.isQuestion)
        XCTAssertTrue(needed.isQuestion)
        XCTAssertTrue(optional.opens)
        XCTAssertFalse(optional.isQuestion)
    }

    func testAFrameThatCannotBeAnsweredOrDrawnIsAFault() {
        let head = "frame=\ntitle=Push?\n"
        XCTAssertEqual(fault("frame=\n" + buttons), "An alert needs a `title`.")
        XCTAssertEqual(fault(head + "\nfield=tag\ntitle=Tag\n"), "An alert with a field needs a button, which sends the answer.")
        XCTAssertEqual(fault(head + (1...4).map { "\nbutton=b\($0)\ntitle=B\n" }.joined()), "An alert takes up to 3 buttons.")
        XCTAssertEqual(fault(head + "progress=0.4\n" + buttons), "The head of an alert has no key `progress`. It takes `title`, `detail` and `class`.")
        XCTAssertEqual(fault(head + "\nitem=cpu\ntitle=CPU\n" + buttons), "An alert can't show the block `item=cpu`. It takes `text`, `number`, `picture`, `box`, `field` and `button`.")
        XCTAssertEqual(fault(head + "\nbutton=go\ntitle=Go\naction=open https://a.com\n"), "The button go of an alert has no key `action`. It takes `title`.")
        XCTAssertEqual(fault(head + chart), "The default view of an alert has no place for `number=tests`. Give the head a `class` to draw a view of your own.")
        XCTAssertEqual(fault(head + "class=gap-2\n\ntext=a\nparent=b\nvalue=A\n"), "In an alert, the part a names the parent b, which no part has.")
        XCTAssertEqual(fault(head + "\nbutton=stop\ntitle=Stop\n\nbutton=stop\ntitle=No\n"), "An alert names `stop` twice. Give each block its own name.")
        XCTAssertEqual(fault(head + "\nfield=button\n" + buttons), "A field of an alert can't be named `button`, which names the pressed button.")
        XCTAssertEqual(fault(head + "\nfield=pick\ntype=choice\n" + buttons), "The field pick of an alert needs options.")
    }

    func testAnAlertWithNoButtonsWaitsForNoAnswerAndStaysForADayUnlessItSetsATime() throws {
        let news = try alert("frame=\ntitle=Build passed\n", time: nil)
        let question = try alert("frame=\ntitle=Push?\n" + buttons, time: nil)
        let short = try alert("frame=\ntitle=Build passed\n", time: "10m")

        XCTAssertFalse(news.waits)
        XCTAssertTrue(question.waits)
        XCTAssertEqual(news.due, start + 86_400)
        XCTAssertEqual(question.due, start + 3_600)
        XCTAssertEqual(short.due, start + 600)
    }

    func testTheTimeLeftCountsDownInWholeMinutesThenHours() {
        XCTAssertEqual(HintWords.timeLeft(until: start + 600, at: start), "10 min left")
        XCTAssertEqual(HintWords.timeLeft(until: start + 600, at: start + 61), "9 min left")
        XCTAssertEqual(HintWords.timeLeft(until: start + 600, at: start + 599), "1 min left")
        XCTAssertEqual(HintWords.timeLeft(until: start + 7_200, at: start), "2 h left")
        XCTAssertEqual(HintWords.timeLeft(until: start + 7_200, at: start + 3_601), "60 min left")
    }

    private let chart = "\nnumber=tests\ntitle=Tests\nvalue=40\nmax=100\nvariant=bar\n"

    private func height(_ alert: PanelAlert) -> CGFloat {
        alert.face.height(columns: SpotTokens.columns)
    }

    func testAnAlertOfWordsAloneDrawsInTheDefaultViewAsTallAsItsWords() throws {
        let words = "frame=\ntitle=Build passed\n"
        let short = try alert(words, sender: nil)
        let lines = try (1...3).map { try alert("frame=\ntitle=Done\ndetail=" + Array(repeating: "line", count: $0).joined(separator: "\\n") + "\n") }
        let steps = zip(lines, lines.dropFirst()).map { height($1) - height($0) }

        XCTAssertFalse(short.face.isOwn)
        XCTAssertNil(short.face.tree.node("openspot.sender"))
        XCTAssertNil(try alert(words + buttons).face.tree.node("push"))
        XCTAssertEqual(steps[0], steps[1])
        XCTAssertLessThan(steps[0], SpotTokens.cell / 2)
        XCTAssertGreaterThan(height(try alert(words + buttons, sender: nil)), height(short))
    }

    func testAnAlertWhoseHeadHasAClassDrawsItsOwnViewWithItsButtonsInIt() throws {
        let own = try alert("frame=\ntitle=Build passed\nclass=gap-2\n" + chart + "\nbox=row\nclass=flex-row\n\nbutton=go\nparent=row\nclass=grow\ntitle=Go\n")

        XCTAssertTrue(own.face.isOwn)
        XCTAssertNotNil(own.face.tree.node("tests"))
        XCTAssertEqual(own.face.tree.node("row")?.children, ["go"])
        XCTAssertNil(own.face.tree.node("openspot.title"))
        XCTAssertEqual(own.buttons.map(\.id), ["go"])
    }

    func testAnOwnViewIsAsTallAsItsBlocksUpToFourRows() throws {
        let head = "frame=\ntitle=Build\nclass=gap-2\n"
        let heights = try ["h-20", "h-24", "h-96"].map { height(try alert(head + "\nbox=a\nclass=\($0)\n")) }

        XCTAssertEqual(heights[1] - heights[0], 16)
        XCTAssertEqual(heights[2], SpotTokens.height(rows: 4))
        XCTAssertEqual(height(try alert(head + "\nbox=a\nclass=h-1\n")), SpotTokens.cell)
    }

    func testEachButtonOfAQuestionLeadsToItsSheetAndOnlyTheMainOneHasAKey() throws {
        let question = try alert("frame=\ntitle=Name?\n\nfield=name\ntitle=Name\nrequired=true\n" + buttons)

        XCTAssertEqual(question.buttons.map { $0.key?.label }, [nil, "⏎"])
    }

    func testAnAnswerPrintsThePressedButtonThenEachFilledField() throws {
        let asked = try alert("frame=\ntitle=Push?\n\nfield=note\ntitle=Note\n\nfield=tag\ntitle=Tag\n" + buttons)

        XCTAssertEqual(asked.answer(pressing: "push", values: ["note": "go\non", "tag": ""]), "button=push\nnote=go\\non\n")
    }
}
