import XCTest
@testable import OpenspotCore

final class FormDraftTests: XCTestCase {
    private let form = ItemForm(title: "New", fields: [
        .init(name: "title", label: "Name", required: true),
        .init(name: "content", label: "Content", type: .multiline, value: "old")
    ])

    func testStartsFromTheFormsValues() {
        XCTAssertEqual(FormDraft(form: form).values, ["title": "", "content": "old"])
    }

    func testAChoiceOfSeveralPicksBesideAFieldKeepsItsPicksAndUnpicksOne() throws {
        let form = try XCTUnwrap(ItemForm(output: Frame(text: "frame=\ntype=form\ntitle=Types\n\nfield=new\ntitle=New type\n\nchoice=keep\ntitle=Types\ntype=multiple\nvalue=b\nvalue=a\n\noption=a\ntitle=A\n\noption=b\ntitle=B\n\noption=c\ntitle=C\n")))
        var draft = FormDraft(form: form)
        let keep = try XCTUnwrap(form.fields.last)

        XCTAssertEqual(draft.values["keep"], "a\nb")
        draft.set(draft.picking("a", false, in: keep), for: "keep")
        XCTAssertEqual(draft.picks(of: keep), ["b"])
        draft.set(draft.picking("c", true, in: keep), for: "keep")
        XCTAssertEqual(draft.picks(of: keep), ["b", "c"])
    }

    func testAFormThatComesBackAfterSaveFocusesItsFirstTextField() {
        var sent = FormDraft(form: form)
        sent.focus(on: .save)
        XCTAssertEqual(sent.focus.at, .save)

        XCTAssertEqual(FormDraft(form: form, after: sent).focus.at, .field("title"))
    }

    func testAChoiceKeepsTheTitleOfItsOptionWhenItChanges() throws {
        let form = ItemForm(title: "New", fields: [.init(name: "kind", label: "Kind", type: .choice, value: "a", options: [.init(id: "a", title: "A"), .init(id: "b", title: "B")])])
        var draft = FormDraft(form: form)
        XCTAssertEqual(draft.menuTitles["kind"], "A")
        draft.set("b", for: "kind")
        XCTAssertEqual(draft.menuTitles["kind"], "B")
    }

    func testAFormReadsTheValueOfASwitchASliderAndAField() throws {
        let form = try XCTUnwrap(ItemForm(output: Frame(text: "frame=\ntype=form\ntitle=Repos\n\nswitch=hidden\ntitle=Hidden\nvalue=true\n\nfield=depth\ntype=slider\ntitle=Depth\nvalue=3\nmin=1\nmax=4\n\nfield=note\ntitle=Note\nvalue=Hi\n")))

        XCTAssertEqual(FormDraft(form: form).values, ["hidden": "true", "depth": "3", "note": "Hi"])
    }

    func testAFormTakesAChoiceASwitchAndASliderWithTheirValues() throws {
        let form = try XCTUnwrap(ItemForm(output: Frame(text: """
        frame=
        type=form
        title=Repos

        choice=editor
        title=Editor

        option=/Applications/Zed.app
        title=Zed

        option=/System/Library/CoreServices/Finder.app
        title=Finder

        switch=hidden
        title=Show hidden folders
        value=true

        field=depth
        type=slider
        title=Depth
        value=2
        min=1
        max=4

        field=note
        title=Note
        type=choice
        """)))

        XCTAssertEqual(form.fields.map(\.type), [.choice, .switch, .slider, .text])
        XCTAssertEqual(form.fields[0].options.map(\.title), ["Zed", "Finder"])
        XCTAssertEqual(form.fields[2].range, 1...4)
        XCTAssertEqual(FormDraft(form: form).values, ["editor": "/Applications/Zed.app", "hidden": "true", "depth": "2", "note": ""])
    }

    func testAFormOfOneChoiceListsItsOptionsAsRowsThatTheArrowsChoose() throws {
        let form = try XCTUnwrap(ItemForm(output: Frame(text: "frame=\ntype=form\ntitle=Editor\n\nchoice=editor\ntitle=Editor\nvalue=b\n\noption=a\ntitle=A\n\noption=b\ntitle=B\n\noption=c\ntitle=C\n")))
        var draft = FormDraft(form: form)

        XCTAssertEqual(draft.choices?.shown.map(\.title), ["A", "B", "C"])
        XCTAssertEqual(draft.choices?.selectedItem?.run, "b")
        XCTAssertEqual(draft.choices?.shown.map(\.isOn), [false, true, false])
        _ = draft.step(by: 1)
        XCTAssertEqual(draft.values["editor"], "c")
        _ = draft.step(by: 3)
        XCTAssertEqual(draft.values["editor"], "c")
        draft.choose("a")
        XCTAssertEqual(draft.values["editor"], "a")
        XCTAssertEqual(draft.choices?.selectedItem?.run, "a")
        XCTAssertEqual(draft.choices?.shown.map(\.isOn), [false, true, false])
        let longer = try XCTUnwrap(ItemForm(output: Frame(text: "frame=\ntype=form\ntitle=Editor\n\nchoice=editor\ntitle=Editor\n\noption=a\n\noption=b\n\noption=c\n\noption=d\n")))
        let rows = [draft, FormDraft(form: longer)].map { SpotTokens.choiceRect(options: $0.pickedField?.options.count ?? 0).height }
        XCTAssertLessThan(rows[0], rows[1])
    }

    func testAChoiceOfSeveralMarksEachPickAndSendsTheOptionThatAPressTurnsOrEachOneThatSelectAllTurnsOn() throws {
        let form = try XCTUnwrap(ItemForm(output: Frame(text: """
        frame=
        type=form
        title=Calendars

        choice=shown
        title=Calendars
        type=multiple
        value=a
        value=c

        option=a
        title=Work · iCloud
        icon=calendar

        option=b
        title=Home

        option=c
        title=Family · iCloud
        icon=list.bullet
        """)))
        var draft = FormDraft(form: form)

        XCTAssertEqual(form.soleChoice?.picks, ["a", "c"])
        XCTAssertEqual(draft.choices?.shown.map(\.title), ["Work · iCloud", "Home", "Family · iCloud"])
        XCTAssertEqual(draft.choices?.shown.map(\.isOn), [true, false, true])
        XCTAssertEqual(draft.choices?.shown.map(\.symbol), ["calendar", nil, "list.bullet"])
        XCTAssertEqual(draft.choices?.selectedItem?.run, "a")
        _ = draft.step(by: 1)
        XCTAssertEqual(draft.values["shown"], "b")
        XCTAssertEqual(draft.togglingAll()?.values["shown"], "b")
        XCTAssertEqual(draft.values["shown"], "b")
        let kept = FormDraft(form: form, after: draft)
        XCTAssertEqual(kept.choices?.selectedItem?.run, "b")
        XCTAssertEqual(kept.values["shown"], "b")
        let all = try XCTUnwrap(ItemForm(output: Frame(text: "frame=\ntype=form\ntitle=A\n\nchoice=shown\ntitle=A\ntype=multiple\nvalue=a\nvalue=b\n\noption=a\n\noption=b\n")))
        XCTAssertEqual(FormDraft(form: all).picksAll, true)
        XCTAssertEqual(FormDraft(form: all).togglingAll()?.values["shown"], "a\nb")
        let none = try XCTUnwrap(ItemForm(output: Frame(text: "frame=\ntype=form\ntitle=A\n\nchoice=shown\ntitle=A\ntype=multiple\n\noption=a\n\noption=b\n")))
        XCTAssertEqual(FormDraft(form: none).togglingAll()?.values["shown"], "a\nb")
        XCTAssertEqual(FormDraft(form: none).picksAll, false)
        XCTAssertNil(FormDraft(form: try XCTUnwrap(ItemForm(output: Frame(text: "frame=\ntype=form\ntitle=A\n\nchoice=one\ntitle=A\n\noption=a\n\noption=b\n")))).togglingAll())
    }

    func testAnOptionKeepsEachColonOfItsTitleBeforeItsIcon() throws {
        let form = try XCTUnwrap(ItemForm(output: Frame(text: "frame=\ntype=form\ntitle=A\n\nchoice=c\ntitle=A\n\noption=a\ntitle=Team: Design\nicon=calendar\n\noption=b\ntitle=B\n\noption=c\n")))

        XCTAssertEqual(form.fields[0].options, [.init(id: "a", title: "Team: Design", icon: "calendar"), .init(id: "b", title: "B"), .init(id: "c", title: "c")])
    }

    func testAFormWithAChoiceAndAFieldKeepsItsControls() throws {
        let form = try XCTUnwrap(ItemForm(output: Frame(text: "frame=\ntype=form\ntitle=Editor\n\nchoice=editor\ntitle=Editor\n\noption=a\ntitle=A\n\nfield=note\ntitle=Note\n")))

        XCTAssertNil(FormDraft(form: form).choices)
    }

    func testAPrefillGoesIntoAnEmptyFirstField() {
        XCTAssertEqual(FormDraft(form: form, prefill: "typed").values["title"], "typed")
    }

    func testAPrefillDoesNotReplaceAValue() {
        let edit = ItemForm(title: "Edit", fields: [.init(name: "title", label: "Name", value: "kept")])

        XCTAssertEqual(FormDraft(form: edit, prefill: "typed").values["title"], "kept")
    }

    func testFindsARequiredFieldWithOnlySpaces() {
        var draft = FormDraft(form: form)
        draft.set("  \n", for: "title")
        XCTAssertEqual(draft.missing?.name, "title")

        draft.set("Name", for: "title")
        XCTAssertNil(draft.missing)
    }

    func testAFormOfOnlyAChoiceIsThePickOfThatChoiceAndReturnSendsIt() throws {
        let one = ItemForm(title: "Kind", fields: [.init(name: "kind", label: "Kind", type: .choice, value: "a", options: [.init(id: "a", title: "A"), .init(id: "b", title: "B")])])
        var draft = FormDraft(form: one)

        XCTAssertEqual(draft.picking, "kind")
        XCTAssertEqual(draft.returnAct, .save)
        XCTAssertEqual(draft.escapeWords, "Cancel")
        XCTAssertTrue(draft.tap("b"))
        XCTAssertEqual(draft.values["kind"], "b")
        XCTAssertTrue(draft.escape())
    }

    func testReturnNamesTheActOfTheFocusedPartAndDoesIt() throws {
        let form = ItemForm(title: "New", fields: [
            .init(name: "name", label: "Name"),
            .init(name: "kind", label: "Kind", type: .choice, value: "a", options: [.init(id: "a", title: "A"), .init(id: "b", title: "B")]),
            .init(name: "gift", label: "Gift", type: .switch, value: "false"),
            .init(name: "note", label: "Note", type: .multiline)
        ])
        var draft = FormDraft(form: form)

        XCTAssertEqual(draft.returnAct, .next)
        XCTAssertFalse(draft.press(.next))
        XCTAssertEqual(draft.returnAct, .choose)
        XCTAssertFalse(draft.press(.choose))
        XCTAssertEqual([draft.returnAct, draft.escapeWords] as [AnyHashable?], [FormAct.choose, "Back"])
        XCTAssertTrue(draft.step(by: 1))
        XCTAssertFalse(draft.press(.choose))
        XCTAssertEqual([draft.values["kind"], draft.picking], ["b", nil])
        draft.focus(on: .field("gift"))
        XCTAssertEqual(draft.returnAct, .turn)
        XCTAssertFalse(draft.press(.turn))
        XCTAssertEqual(draft.values["gift"], "true")
        draft.focus(on: .field("note"))
        XCTAssertNil(draft.returnAct)
        draft.focus(on: .save)
        XCTAssertTrue(draft.press(try XCTUnwrap(draft.returnAct)))
    }
}
