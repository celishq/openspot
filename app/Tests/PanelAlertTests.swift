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
        XCTAssertEqual(fault(head + "progress=0.4\n" + buttons), "The head of an alert has no key `progress`. It takes `title` and `detail`.")
        XCTAssertEqual(fault(head + "\nitem=cpu\ntitle=CPU\n" + buttons), "An alert can't show the block `item=cpu`. It takes `text`, `number`, `picture`, `box`, `field` and `button`.")
        XCTAssertEqual(fault(head + "\nbutton=go\ntitle=Go\naction=open https://a.com\n"), "The button go of an alert has no key `action`. It takes `title`.")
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

    func testTheCardDrawsTheBlocksOfTheProgramAndIsAsTallAsTheyNeed() throws {
        let words = "frame=\ntitle=Build passed\n"
        let long = "frame=\ntitle=Done\ndetail=" + String(repeating: "a line of words ", count: 12) + "\n"
        let chart = "\nnumber=tests\ntitle=Tests\nvalue=40\nmax=100\nvariant=bar\n"
        let row = try alert(words, sender: nil)
        let tall = try alert(long)
        let drawn = try alert(words + chart)

        XCTAssertEqual(row.face.rows, 1)
        XCTAssertEqual(tall.face.rows, 2)
        XCTAssertEqual(try alert(words + buttons).face.rows, 2)
        XCTAssertGreaterThan(try alert(words + chart + buttons).face.rows, drawn.face.rows)
        XCTAssertNotNil(drawn.face.tree.node("tests"))
        XCTAssertNil(try alert(words + buttons).face.tree.node("push"))
        XCTAssertNil(row.face.tree.node("openspot.sender"))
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
