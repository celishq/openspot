import XCTest
@testable import OpenspotCore

final class PanelNoteTests: XCTestCase {
    private let start = Date(timeIntervalSince1970: 1000)

    private func note(_ frame: String, sender: String? = "Claude Code", lasts: TimeInterval? = 600) throws -> PanelNote {
        try PanelNote(frame: frame, sender: sender, lasts: lasts, at: start)
    }

    private func fault(_ frame: String) -> String? {
        do {
            _ = try note(frame)
            return nil
        } catch {
            return (error as? SpotError)?.reason
        }
    }

    private let buttons = "\nbutton=stop\ntitle=Stop\n\nbutton=push\ntitle=Push\n"

    func testAFrameGivesTheTitleTheDetailAndTheButtonsInOrder() throws {
        let asked = try note("frame=\ntitle=Push this branch?\ndetail=3 commits\n" + buttons)

        XCTAssertEqual(asked.sender, "Claude Code")
        XCTAssertEqual(asked.title, "Push this branch?")
        XCTAssertEqual(asked.detail, "3 commits")
        XCTAssertEqual(asked.buttons.map(\.id), ["stop", "push"])
        XCTAssertEqual(asked.buttons.map(\.title), ["Stop", "Push"])
        XCTAssertFalse(asked.opens)
        XCTAssertFalse(asked.isQuestion)
    }

    func testANoteWithAChoiceOrARequiredFieldIsAQuestionAndOneWithAnOptionalFieldOnlyOpens() throws {
        let choice = try note("frame=\ntitle=Keep?\n\nfield=answer\ntype=choice\n\noption=merge\nparent=answer\ntitle=Merge\n" + buttons)
        let needed = try note("frame=\ntitle=Name?\n\nfield=name\ntitle=Name\nrequired=true\n" + buttons)
        let optional = try note("frame=\ntitle=Push?\n\nfield=note\ntitle=Note\n" + buttons)

        XCTAssertTrue(choice.isQuestion)
        XCTAssertTrue(needed.isQuestion)
        XCTAssertTrue(optional.opens)
        XCTAssertFalse(optional.isQuestion)
    }

    func testAFrameThatCannotBeAnsweredOrDrawnIsAFault() {
        let head = "frame=\ntitle=Push?\n"
        XCTAssertEqual(fault("frame=\n" + buttons), "A note needs a `title`.")
        XCTAssertEqual(fault(head + "\nfield=tag\ntitle=Tag\n"), "A note with a field needs a button, which sends the answer.")
        XCTAssertEqual(fault(head + (1...4).map { "\nbutton=b\($0)\ntitle=B\n" }.joined()), "A note takes up to 3 buttons.")
        XCTAssertEqual(fault(head + "progress=0.4\n" + buttons), "The head of a note has no key `progress`. It takes `title` and `detail`.")
        XCTAssertEqual(fault(head + "\nnumber=cpu\nvalue=4\n" + buttons), "A note takes only `button`, `field` and `option` blocks: number=cpu")
        XCTAssertEqual(fault(head + "\nbutton=go\ntitle=Go\naction=open https://a.com\n"), "The button go of a note has no key `action`. It takes `title`.")
        XCTAssertEqual(fault(head + "\nbutton=stop\ntitle=Stop\n\nbutton=stop\ntitle=No\n"), "A note names `stop` twice. Give each button and field its own name.")
        XCTAssertEqual(fault(head + "\nfield=button\n" + buttons), "A field of a note can't be named `button`, which names the pressed button.")
        XCTAssertEqual(fault(head + "\nfield=pick\ntype=choice\n" + buttons), "The field pick of a note needs options.")
    }

    func testANoteWithNoButtonsIsNewsThatStaysForADayUnlessItSetsATime() throws {
        let news = try note("frame=\ntitle=Build passed\n", lasts: nil)
        let question = try note("frame=\ntitle=Push?\n" + buttons, lasts: nil)
        let short = try note("frame=\ntitle=Build passed\n", lasts: 600)

        XCTAssertTrue(news.isNews)
        XCTAssertFalse(question.isNews)
        XCTAssertEqual(news.due, start + 86_400)
        XCTAssertEqual(question.due, start + 3_600)
        XCTAssertEqual(short.due, start + 600)
    }

    func testTheTimeLeftCountsDownInWholeMinutesThenHours() throws {
        let short = try note("frame=\ntitle=Push?\n" + buttons, lasts: 600)
        let long = try note("frame=\ntitle=Push?\n" + buttons, lasts: 7_200)

        XCTAssertEqual(short.timeLeft(at: start), "10 min left")
        XCTAssertEqual(short.timeLeft(at: start + 61), "9 min left")
        XCTAssertEqual(short.timeLeft(at: start + 599), "1 min left")
        XCTAssertEqual(long.timeLeft(at: start), "2 h left")
        XCTAssertEqual(long.timeLeft(at: start + 3_601), "60 min left")
    }

    func testAnAnswerPrintsThePressedButtonThenEachFilledField() throws {
        let asked = try note("frame=\ntitle=Push?\n\nfield=note\ntitle=Note\n\nfield=tag\ntitle=Tag\n" + buttons)

        XCTAssertEqual(asked.answer(pressing: "push", values: ["note": "go\non", "tag": ""]), "button=push\nnote=go\\non\n")
    }
}
