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
        let form = try XCTUnwrap(ItemForm(output: Frame(text: "form=\ntitle=Types\n\nfield=new\ntitle=New type\n\nfield=keep\ntype=[choice]\ntitle=Types\nvalue=b\nvalue=a\n\noption=a\nparent=keep\ntitle=A\n\noption=b\nparent=keep\ntitle=B\n\noption=c\nparent=keep\ntitle=C\n")))
        var draft = FormDraft(form: form)
        let keep = try XCTUnwrap(form.fields.last)

        XCTAssertEqual(draft.values["keep"], "a\nb")
        draft.set(draft.picking("a", false, in: keep), for: "keep")
        XCTAssertEqual(draft.picks(of: keep), ["b"])
        draft.set(draft.picking("c", true, in: keep), for: "keep")
        XCTAssertEqual(draft.picks(of: keep), ["b", "c"])
    }

    func testAFormOfOnlyReadOnlyFieldsShowsThemAndClosesWithDone() throws {
        let form = try XCTUnwrap(ItemForm(output: Frame(text: "form=copy\ntitle=Token\n\nfield=command\ntitle=Command\nvalue=curl x\nreadonly=true\n")))
        let draft = FormDraft(form: form)

        XCTAssertEqual(form.fields.map(\.isReadOnly), [true])
        XCTAssertEqual(draft.values["command"], "curl x")
        XCTAssertNil(draft.focusedField)
        XCTAssertEqual(draft.returnAct, .save)
        XCTAssertEqual(draft.escapeWords, "Done")
        XCTAssertEqual(FormDraft(form: self.form).escapeWords, "Cancel")
    }

    func testAFormOfOnlyLinesOfTextStacksEachLabelAboveItsField() {
        let name = ItemForm(title: "Add", fields: [.init(name: "name", label: "Name")])
        let shown = ItemForm(title: "Token", fields: [.init(name: "command", label: "Command", type: .multiline, isReadOnly: true)])
        let kind = ItemForm(title: "Kind", fields: [.init(name: "name", label: "Name"), .init(name: "on", label: "On", type: .switch)])

        XCTAssertEqual([name, shown, kind, form].map(\.isStacked), [true, true, false, false])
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

    func testAFormTakesAChoiceASwitchAndASliderWithTheirValues() throws {
        let form = try XCTUnwrap(ItemForm(output: Frame(text: """
        form=
        title=Repos

        field=editor
        type=choice
        title=Editor

        option=/Applications/Zed.app
        parent=editor
        title=Zed

        option=/System/Hub/CoreServices/Finder.app
        parent=editor
        title=Finder

        field=hidden
        type=bool
        title=Show hidden folders
        value=true

        field=depth
        type=number
        variant=slider
        title=Depth
        value=2
        min=1
        max=4

        field=note
        title=Note
        type=text
        """)))

        XCTAssertEqual(form.fields.map(\.type), [.choice, .switch, .slider, .text])
        XCTAssertEqual(form.fields[0].options.map(\.title), ["Zed", "Finder"])
        XCTAssertEqual(form.fields[2].range, 1...4)
        XCTAssertEqual(FormDraft(form: form).values, ["editor": "/Applications/Zed.app", "hidden": "true", "depth": "2", "note": ""])
    }

    func testAFormOfOneChoiceListsItsOptionsAsRowsThatTheArrowsChoose() throws {
        let form = try XCTUnwrap(ItemForm(output: Frame(text: "form=\ntitle=Editor\n\nfield=editor\ntype=choice\ntitle=Editor\nvalue=b\n\noption=a\nparent=editor\ntitle=A\n\noption=b\nparent=editor\ntitle=B\n\noption=c\nparent=editor\ntitle=C\n")))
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
        let longer = try XCTUnwrap(ItemForm(output: Frame(text: "form=\ntitle=Editor\n\nfield=editor\ntype=choice\ntitle=Editor\n\noption=a\nparent=editor\n\noption=b\nparent=editor\n\noption=c\nparent=editor\n\noption=d\nparent=editor\n")))
        let rows = [draft, FormDraft(form: longer)].map { SpotTokens.choiceRect(options: $0.pickedField?.options.count ?? 0).height }
        XCTAssertLessThan(rows[0], rows[1])
    }

    func testAChoiceOfSeveralMarksEachPickAndSendsTheOptionThatAPressTurnsOrEachOneThatSelectAllTurnsOn() throws {
        let form = try XCTUnwrap(ItemForm(output: Frame(text: """
        form=
        title=Calendars

        field=shown
        type=[choice]
        title=Calendars
        value=a
        value=c

        option=a
        parent=shown
        title=Work · iCloud
        icon=calendar

        option=b
        parent=shown
        title=Home

        option=c
        parent=shown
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
        let all = try XCTUnwrap(ItemForm(output: Frame(text: "form=\ntitle=A\n\nfield=shown\ntype=[choice]\ntitle=A\nvalue=a\nvalue=b\n\noption=a\nparent=shown\n\noption=b\nparent=shown\n")))
        XCTAssertEqual(FormDraft(form: all).picksAll, true)
        XCTAssertEqual(FormDraft(form: all).togglingAll()?.values["shown"], "a\nb")
        let none = try XCTUnwrap(ItemForm(output: Frame(text: "form=\ntitle=A\n\nfield=shown\ntype=[choice]\ntitle=A\n\noption=a\nparent=shown\n\noption=b\nparent=shown\n")))
        XCTAssertEqual(FormDraft(form: none).togglingAll()?.values["shown"], "a\nb")
        XCTAssertEqual(FormDraft(form: none).picksAll, false)
        XCTAssertNil(FormDraft(form: try XCTUnwrap(ItemForm(output: Frame(text: "form=\ntitle=A\n\nfield=one\ntype=choice\ntitle=A\n\noption=a\nparent=one\n\noption=b\nparent=one\n")))).togglingAll())
    }

    func testAnOptionKeepsEachColonOfItsTitleBeforeItsIcon() throws {
        let form = try XCTUnwrap(ItemForm(output: Frame(text: "form=\ntitle=A\n\nfield=c\ntype=choice\ntitle=A\n\noption=a\nparent=c\ntitle=Team: Design\nicon=calendar\n\noption=b\nparent=c\ntitle=B\n\noption=c\nparent=c\n")))

        XCTAssertEqual(form.fields[0].options, [.init(id: "a", title: "Team: Design", icon: "calendar"), .init(id: "b", title: "B"), .init(id: "c", title: "c")])
    }

    func testAFormWithAChoiceAndAFieldKeepsItsControls() throws {
        let form = try XCTUnwrap(ItemForm(output: Frame(text: "form=\ntitle=Editor\n\nfield=editor\ntype=choice\ntitle=Editor\n\noption=a\nparent=editor\ntitle=A\n\nfield=note\ntitle=Note\n")))

        XCTAssertNil(FormDraft(form: form).choices)
    }

    func testAPrefillGoesIntoAnEmptyFirstFieldAndDoesNotReplaceAValue() {
        let edit = ItemForm(title: "Edit", fields: [.init(name: "title", label: "Name", value: "kept")])

        XCTAssertEqual(FormDraft(form: form, prefill: "typed").values["title"], "typed")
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
