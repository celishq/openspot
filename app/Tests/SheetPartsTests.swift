import XCTest
@testable import OpenspotCore

final class SheetPartsTests: XCTestCase {
    private let lights = """
    frame=
    class=gap-inner

    text=lights
    value=Lights
    class=font-section

    field=left
    type=bool
    title=Left
    value=false

    field=brightness
    type=number
    variant=slider
    value=80
    max=100

    field=color
    type=choice
    variant=swatches
    value=green

    option=red
    parent=color
    color=#ff0000

    option=green
    parent=color
    color=#00ff00

    text=battery
    value=Battery 68%

    button=reload
    title=Reload
    icon=arrow.clockwise

    button=quit
    title=Quit
    shortcut=cmd+q
    close=true
    """

    private func panel(_ text: String) throws -> SheetParts {
        try XCTUnwrap(SheetParts(output: Frame(text: text.placed)))
    }

    func testThePartsMarkTheAnswerToEachChangeAndAnEqualPollChangesNothing() throws {
        var parts = try panel(lights)
        let first = parts

        parts.take(Frame(text: lights.placed), answering: parts.generation)
        XCTAssertEqual(parts, first)

        parts.set("90", of: "brightness")
        parts.take(Frame(text: lights.placed), answering: parts.generation)
        let answered = parts.answered
        parts.take(Frame(text: lights.placed), answering: parts.generation - 1)

        XCTAssertNotEqual(answered, first.answered)
        XCTAssertEqual(parts.answered, answered)
    }

    func testThePartsKeepTheTimeOfTheLastChangeOfEachPictureWhenTheyArrive() throws {
        let folder = try temporaryFolder()
        let file = folder.appendingPathComponent("cover.png")
        try Data([1]).write(to: file)
        let changed = Date(timeIntervalSince1970: 1_700_000_000)
        try FileManager.default.setAttributes([.modificationDate: changed], ofItemAtPath: file.path)
        let missing = folder.appendingPathComponent("gone.png").path

        let parts = try XCTUnwrap(SheetParts(output: Frame(text: "picture=cover\nvalue=\(file.path)\n\npicture=gone\nvalue=\(missing)\n".placed)))

        XCTAssertEqual(parts.pictureTimes[file.path], changed.timeIntervalSince1970)
        XCTAssertNil(parts.pictureTimes[missing])
    }

    func testASetValueAndReadsOfThePicturesReadNoFile() throws {
        var parts = try XCTUnwrap(SheetParts(output: Frame(text: "picture=cover\nvalue=/tmp/openspot-cover.png\n\nfield=note\nvalue=a\n".placed)))
        let reads = PictureFile.reads

        parts.set("b", of: "note")
        for _ in 0..<10 { _ = parts.pictureTimes["/tmp/openspot-cover.png"] }

        XCTAssertEqual(PictureFile.reads, reads)
    }

    func testAButtonThatOnlyTheCardShowsIsAPartOfTheCardAndNoAction() {
        let outputCheck = FrameCheck(text: "frame=\nclass=gap-inner strip:flex-row\n\nnumber=next\nvalue=09:30\n\nbutton=join-now\ntitle=Join\nclass=hidden strip:flex\n\nbox=list\nrole=list\n\nbutton=tick\nparent=list\ntitle=Mark as done\n")
        let output = outputCheck.output

        XCTAssertEqual(output.face.shown(in: Style.Variant.card(.strip)), ["next", "join-now", "list", "tick"])
        XCTAssertEqual(output.face.shown(in: [.sheet]), ["next", "list", "tick"])
        XCTAssertEqual(output.actions.map(\.id), ["tick"])
        XCTAssertEqual(outputCheck.partFaults, [])
    }

    func testATextOrANumberTakesAColourForItsBarAndOtherPartsDoNot() {
        let output = Frame(text: "number=next\nvalue=09:30\ncolor=#1BADF8\n\ntext=work\ncolor=#ff9500\n\nnumber=odd\nvalue=1\ncolor=blue\n\nfield=disk\ntype=bool\nvalue=true\ncolor=#1BADF8\n".placed)

        XCTAssertEqual(output.parts.map(\.color), [PartColor(text: "#1BADF8"), PartColor(text: "#ff9500"), nil, nil])
    }

    private func views(_ names: String...) -> [BlockKind] {
        BlockKind.all + names.map { BlockKind(view: $0, source: "/spots/\($0).swift") }
    }

    func testAViewBlockKeepsItsOwnKeysForItsViewAndOtherPartsKeepNone() {
        let output = Frame(text: "frame=\ntitle=Card\nclass=gap-inner\n\nsteps=steps\nstep=words\nword=flip\nword=column\n\ntext=note\nvalue=Hi\n", kinds: views("steps"))

        XCTAssertEqual(output.tree.node("steps")?.values["word"], ["flip", "column"])
        XCTAssertEqual(output.tree.node("steps")?.values["step"], ["words"])
        XCTAssertEqual(output.tree.node("note")?.values, [:])
    }

    func testAViewBlockAlsoGetsEachRowOfItsFrameWithItsKeysInOrder() {
        let output = Frame(text: "frame=\nclass=gap-inner\n\ngallery=gallery\nmode=all\n\nbox=list\nrole=list\n\nitem=a\ntitle=One\ndata.tag=x\ndata.tag=y\nparent=list\n\nitem=b\ndetail=two\\nlines\nparent=list\n\ntext=note\nvalue=Hi\n", kinds: views("gallery"))

        XCTAssertEqual(output.rows, [["item", "a", "title", "One", "data.tag", "x", "data.tag", "y", "parent", "list"], ["item", "b", "detail", "two\nlines", "parent", "list"]])
        XCTAssertEqual(output.tree.node("gallery")?.values, ["gallery": ["gallery"], "mode": ["all"]])
        XCTAssertEqual(output.items.map(\.run), ["a", "b"])
    }

    func testAViewBlockOfAFrameWithNoRowGetsNoRows() {
        let output = Frame(text: "frame=\nclass=gap-inner\n\ngallery=gallery\nmode=all\n", kinds: views("gallery"))

        XCTAssertEqual(output.tree.node("gallery")?.values, ["gallery": ["gallery"], "mode": ["all"]])
        XCTAssertEqual(output.rows, [])
    }

    func testAnUnknownToneIsAFault() {
        let outputCheck = FrameCheck(text: "frame=\nclass=gap-inner\n\ntext=late\nvalue=Late\ncolor=bad\n\ntext=now\nvalue=Standup\ncolor=on\n\nnumber=disk\nvalue=90\nmax=100\ncolor=bad\n")

        XCTAssertEqual(outputCheck.partFaults, ["the part now needs a color as #rrggbb or accent, good, warn or bad: on"])
    }

    func testASetValueKeepsThePlacementOfTheParts() throws {
        var panel = try panel(lights)
        let height = panel.height

        panel.set("true", of: "left")
        panel.set("20", of: "brightness")
        panel.set("#ff0000", of: "color")

        XCTAssertEqual(panel.height, height)
    }

    func testASetValueReachesThePartThatTheTreeDraws() throws {
        var panel = try panel(lights)

        panel.set("true", of: "left")

        XCTAssertEqual(panel.tree.node("left")?.part?.control, .toggle(true))
        XCTAssertEqual(panel.inputs.first { $0.key == "left" }?.value, "true")
    }

    func testAScriptThatPrintsPartsIsAList() {
        XCTAssertEqual(Frame(text: lights.placed).kind, .list)
    }

    func testAListMakesASheetThatHoldsItsItemsAndDrawsNoParts() {
        let list = SheetParts(output: Frame(text: "text=a\nvalue=A\n"))

        XCTAssertTrue(list.showsRows)
        XCTAssertFalse(list.holdsParts)
    }

    func testWhatABlockPrintsDecidesItsControl() throws {
        let parts = try panel(lights).parts

        XCTAssertEqual(parts.map(\.id), ["lights", "left", "brightness", "color", "battery", "reload", "quit"])
        XCTAssertEqual(try panel(lights).tree.node("lights")?.style.font, .section)
        XCTAssertEqual(parts[1].control, .toggle(false))
        XCTAssertEqual(parts[2].control, .slider(level: 80, min: 0, max: 100))
        XCTAssertEqual(parts[3].control, .swatches([.init(id: "red", title: "red", color: "#ff0000"), .init(id: "green", title: "green", color: "#00ff00")], value: "green"))
        XCTAssertEqual(parts[4].control, .none)
        XCTAssertEqual(parts[5].press, .line)
        XCTAssertEqual(parts[5].icon, .symbol("arrow.clockwise"))
        XCTAssertEqual(parts[6].press, .line)
        XCTAssertEqual(parts[6].after, .close)
    }

    func testEachKindKeepsItsDataInValue() throws {
        let parts = try panel("field=wifi\ntype=bool\nvalue=true\n\nfield=volume\ntype=number\nvariant=slider\nvalue=40\nmax=100\n\nfield=name\nvalue=Ann\n\nnumber=history\nvariant=series\nvalue=2\nvalue=4\n").parts

        XCTAssertEqual(parts.dropLast().map(\.control), [
            .toggle(true), .slider(level: 40, min: 0, max: 100), .text("Ann", placeholder: nil, isReadOnly: false)
        ])
        XCTAssertEqual(parts.last?.number?.points, [2, 4])
    }

    func testOnLevelTextAndPointAreNoLongerTheDataOfAKind() throws {
        let parts = try panel("field=wifi\ntype=bool\non=true\n\nfield=volume\ntype=number\nvariant=slider\nlevel=40\n\nfield=name\ntext=Ann\n\nnumber=history\npoint=2\n").parts

        XCTAssertEqual(parts.dropLast().map(\.control), [.toggle(false), .slider(level: 0, min: 0, max: 100), .text("", placeholder: nil, isReadOnly: false)])
        XCTAssertEqual(parts.last?.number?.points, [])
        for (kind, key) in [("field", "on"), ("field", "level"), ("field", "text"), ("number", "point")] {
            XCTAssertEqual(BlockKind.faults(in: TextBlock(fields: [.init(key: kind, value: "a"), .init(key: key, value: "1")])), ["the part a has an unknown key: \(key)"])
        }
    }

    func testAMenuAndATextAreaReadTheirOptions() throws {
        let parts = try panel("""
        field=source
        type=choice
        value=en

        option=auto
        parent=source
        title=Auto

        option=en
        parent=source
        title=English

        field=output
        value=one\\ntwo
        placeholder=Translation
        readonly=true
        """).parts

        XCTAssertEqual(parts[0].control, .menu([.init(id: "auto", title: "Auto"), .init(id: "en", title: "English")], value: "en"))
        XCTAssertEqual(parts[1].control, .text("one\ntwo", placeholder: "Translation", isReadOnly: true))
    }

    func testAChoiceTakesTheOptionsThatNameItAsParentWithEachTitleAndIconWhole() {
        let output = Frame(text: "field=c\ntype=choice\nvalue=b\n\noption=a\nparent=c\ntitle=Team: 09:30\nicon=https://example.com/a.png\n\noption=b\nparent=c\n\nfield=f\n\noption=x\nparent=c\n".placed)

        XCTAssertEqual(output.parts.map(\.id), ["c", "f"])
        XCTAssertEqual(output.parts.first?.control, .menu([.init(id: "a", title: "Team: 09:30", icon: "https://example.com/a.png"), .init(id: "b", title: "b"), .init(id: "x", title: "x")], value: "b"))
        XCTAssertEqual(output.errors, [])
    }

    func testValuesGoToTheScriptAsOneBlock() throws {
        var panel = try panel(lights)
        panel.set("true", of: "left")
        panel.set("20", of: "brightness")

        let block = try XCTUnwrap(TextBlock.blocks(in: Message(ScriptEntry.show.name, inputs: panel.inputs).text ?? "").first)

        XCTAssertNil(block.value("input.lights"))
        XCTAssertEqual(block.value("input.left"), "true")
        XCTAssertEqual(block.value("input.brightness"), "20")
        XCTAssertEqual(block.value("input.color"), "green")
        XCTAssertNil(block.value("input.battery"))
    }

    func testAnOlderAnswerIsDropped() throws {
        var panel = try panel("field=input\nvalue=one\n\nfield=output\nvalue=old\n")
        let first = panel.set("two", of: "input")
        let second = panel.set("three", of: "input")

        XCTAssertFalse(panel.take(Frame(text: "field=input\nvalue=two\n\nfield=output\nvalue=stale\n".placed), answering: first))
        XCTAssertEqual(panel.parts[1].control, .text("old", placeholder: nil, isReadOnly: false))
        XCTAssertTrue(panel.take(Frame(text: "field=input\nvalue=three\n\nfield=output\nvalue=new\n".placed), answering: second))
        XCTAssertEqual(panel.parts[1].control, .text("new", placeholder: nil, isReadOnly: false))
    }

    func testAnAnswerKeepsTheTextThePersonIsEditing() throws {
        var panel = try panel("field=input\nvalue=one\n")
        let call = panel.set("two ", of: "input")

        panel.take(Frame(text: "field=input\nvalue=two\n".placed), answering: call, keeping: "input")

        XCTAssertEqual(panel.parts[0].control, .text("two ", placeholder: nil, isReadOnly: false))
    }

    func testAPressCanReplaceAnyText() throws {
        var panel = try panel("field=input\nvalue=one\n")
        let call = panel.advance()

        panel.take(Frame(text: "field=input\nvalue=swapped\n".placed), answering: call)

        XCTAssertEqual(panel.parts[0].control, .text("swapped", placeholder: nil, isReadOnly: false))
    }

    func testTheHintListsTheKeysOfItsParts() throws {
        XCTAssertEqual(try panel(lights).hint, "⌘Q Quit   Esc Close")
        XCTAssertEqual(try panel("frame=\nclass=gap-inner\n\nbutton=swap\nicon=arrow.up.arrow.down\nshortcut=cmd+shift+s\n").hint, "⇧⌘S Swap   Esc Close")
    }

    func testAButtonCanTakeEscapeAndThenTheHintHasNoCloseOfItsOwn() throws {
        let sheet = try panel("frame=\nclass=grid grid-cols-2 gap-inner\n\nbutton=cancel\ntitle=Cancel\nshortcut=escape\n\nbutton=remove\ntitle=Move to Trash\nshortcut=cmd+return\n")

        XCTAssertEqual(sheet.parts.first?.key, ActionKey(name: "escape"))
        XCTAssertEqual(sheet.hint, "Esc Cancel   ⌘⏎ Move to Trash")
        XCTAssertEqual(FrameCheck(text: "button=a\ntitle=A\nshortcut=cmd+escape\n".placed).partFaults, ["the button a has shortcut=cmd+escape, which a button cannot take. Use cmd or shift with a letter, a digit, return, backspace or a comma, or escape"])
    }

    func testAButtonThatCannotBeAnActionIsAFaultThatSaysWhy() {
        let key = "the button b has shortcut=ctrl+k, which a button cannot take. Use cmd or shift with a letter, a digit, return, backspace or a comma, or escape"
        let actionCheck = FrameCheck(text: "frame=\nclass=gap-inner\n\ntext=t\n\nbox=list\nrole=list\n\nbutton=b\nparent=list\ntitle=B\nshortcut=ctrl+k\n\nbutton=c\nparent=list\nicon=trash\n\nitem=r\nparent=list\nshortcut=⌃⌥K\n")
        let action = actionCheck.output

        XCTAssertEqual(action.actions, [])
        XCTAssertEqual(action.errors, [])
        XCTAssertEqual(actionCheck.sheetFaults, [key, "the button c needs a title", "the part r has an unknown key: shortcut"])
        XCTAssertEqual(FrameCheck(text: "frame=\nclass=gap-inner\n\nbutton=b\ntitle=B\nshortcut=ctrl+k\n").partFaults, [key])
    }

    func testASheetOfRowsDrawsKeysOnlyWhenItsDrawingPlacesAButtonWithAKey() throws {
        let rows = "box=files\nrole=list\n\ntext=a\nparent=files\nvalue=A\n\n"
        let drawn = try XCTUnwrap(SheetParts(output: Frame(text: "frame=\nclass=gap-inner\n\n\(rows)button=cancel\nshortcut=escape\n")))
        let actions = SheetParts(output: Frame(text: "frame=\nclass=gap-inner\n\n\(rows)text=t\n\nbutton=reveal\nparent=files\nshortcut=cmd+return\n"))

        XCTAssertTrue(drawn.drawsKeys)
        XCTAssertFalse(actions.drawsKeys)
    }

    func testAnEveryLineIsAnUnknownKindThatASheetSkips() throws {
        XCTAssertEqual(FrameCheck(text: "on=clock.5\n\ntext=a\nvalue=A\n".placed).sheetFaults, ["cannot read the block that starts: on=clock.5"])
        XCTAssertEqual(try panel("on=clock.5\n\ntext=a\nvalue=A\n").parts.map(\.id), ["a"])
    }

    func testTheHintSaysThatAPressStopsARunningPart() throws {
        let sheet = try panel("frame=\nclass=grid grid-cols-2 gap-inner\n\nbutton=quit\ntitle=Quit\nshortcut=cmd+q\n\nbutton=swap\ntitle=Swap\nshortcut=cmd+s\n")

        XCTAssertEqual(sheet.hint(stopping: { $0.id == "quit" }), "⌘Q Stop   ⌘S Swap   Esc Close")
        XCTAssertEqual(sheet.hint(stopping: { _ in false }), sheet.hint)
    }

    func testTheCatalogReportsWhatAPartCannotHold() {
        XCTAssertEqual(FrameCheck(text: lights.placed).partFaults, [])
        XCTAssertEqual(FrameCheck(text: "text=a\ncolour=red\n".placed).partFaults, ["the part a has an unknown key: colour"])
        XCTAssertEqual(FrameCheck(text: "field=a\ntype=choice\noption=en:English\n".placed).partFaults, ["the part a has an unknown key: option"])
        XCTAssertEqual(FrameCheck(text: "field=a\ntype=choice\nvariant=swatches\n\noption=x\nparent=a\ncolor=red\n".placed).partFaults, ["the part a needs a color as #rrggbb or accent, good, warn or bad: red"])
        XCTAssertEqual(FrameCheck(text: "text=a\nshortcut=nope+a\n".placed).partFaults, ["the part a has an unknown key: shortcut"])
        XCTAssertEqual(FrameCheck(text: "text=a\nvalue=9%\ncolor=bad\n".placed).partFaults, [])
        XCTAssertEqual(FrameCheck(text: "text=a\nvalue=9%\ncolor=red\n".placed).partFaults, ["the part a needs a color as #rrggbb or accent, good, warn or bad: red"])
    }

    func testAPartOrAnActionCalledShowIsAFault() {
        XCTAssertEqual(FrameCheck(text: "text=show\nvalue=A\n".placed).partFaults, ["a part cannot be called show"])
        XCTAssertEqual(FrameCheck(text: "button=show\ntitle=A\n".placed).partFaults, ["an action cannot be called show"])
    }

    func testAPartCanBeCalledCallOrArgBecauseAValueRidesInsideTheInputOfACall() {
        for id in ["call", "reason", "arg", "input"] {
            XCTAssertEqual(FrameCheck(text: "field=\(id)\nvalue=A\n".placed).partFaults, [])
        }
    }

    func testAPartOrAnActionNamedForAHandlerIsAFaultButAPressActionChangesThePick() {
        for id in ["press", "schedule", "search", "every"] {
            XCTAssertEqual(FrameCheck(text: "text=\(id)\nvalue=A\n".placed).partFaults, ["a part cannot be called \(id)"])
        }
        XCTAssertEqual(FrameCheck(text: "button=schedule\ntitle=A\n".placed).partFaults, ["an action cannot be called schedule"])
        XCTAssertEqual(FrameCheck(text: "button=press\ntitle=Show\n".placed).partFaults, [])
        XCTAssertEqual(FrameCheck(text: "button=open\ntitle=Show\n".placed).partFaults, [])
    }

    func testRunIsAnIdThatAScriptCanGiveAPartOrAnAction() {
        XCTAssertEqual(FrameCheck(text: "text=run\nvalue=A\n".placed).partFaults, [])
        XCTAssertEqual(FrameCheck(text: "button=run\ntitle=A\n".placed).partFaults, [])
    }

    func testArrowsSelectThePartsThatReturnCanUse() throws {
        var sheet = try panel("""
        frame=
        class=gap-inner

        field=key
        type=shortcut
        title=Key
        value=ctrl+space

        text=note
        value=Note

        field=wifi
        type=bool
        title=Wi-Fi
        value=true

        button=reload
        title=Reload
        """)

        XCTAssertEqual(sheet.selectedPart?.id, "key")
        sheet.moveLine(by: 1)
        XCTAssertEqual(sheet.selectedPart?.id, "wifi")
        sheet.moveLine(by: 1)
        sheet.moveLine(by: 1)
        XCTAssertEqual(sheet.selectedPart?.id, "reload")
        sheet.moveLine(by: -3)
        XCTAssertEqual(sheet.selectedPart?.id, "key")
    }

    func testASheetOpensWithItsFirstPartSelected() throws {
        let sheet = try panel("text=note\nvalue=Note\n\nfield=key\ntype=shortcut\nvalue=ctrl+space\n\nfield=wifi\ntype=bool\nvalue=true\n")

        XCTAssertEqual(sheet.selectedPart?.id, "key")
    }

    func testALineWithNoIconKeepsTheIconColumnOnlyWhereALineHasOne() throws {
        let list = try XCTUnwrap(SheetParts(output: Frame(text: "frame=\nclass=gap-inner\n\nbutton=all\ntitle=All\nicon=cpu\n\ntext=top\nvalue=launchd\n")))
        let plain = try XCTUnwrap(SheetParts(output: Frame(text: "frame=\nclass=gap-inner\n\ntext=top\nvalue=launchd\n")))
        let pictured = try XCTUnwrap(SheetParts(output: Frame(text: "frame=\nclass=gap-inner\n\npicture=art\nvalue=/a.heic\n\ntext=top\nvalue=launchd\n")))

        XCTAssertEqual(list.parts.map(list.keepsIconColumn), [false, true])
        XCTAssertEqual(plain.parts.map(plain.keepsIconColumn), [false])
        XCTAssertEqual(pictured.parts.map(pictured.keepsIconColumn), [false, false])
    }

    func testARoundButtonWithNoWordsKeepsNoIconColumn() throws {
        let sheet = try XCTUnwrap(SheetParts(output: Frame(text: "frame=\nclass=gap-inner\n\ntext=all\nvalue=All\nicon=cpu\n\nbutton=stop\ntitle=Stop\nicon=stop.fill\nclass=rounded-full sr-only\n")))

        XCTAssertEqual(sheet.parts.map(sheet.keepsIconColumn), [false, false])
    }

    func testPointsWithNoDetailStillDrawANumberSeries() throws {
        let part = try XCTUnwrap(try panel("number=history\nvariant=series\nvalue=2\nvalue=4\n").parts.first)

        XCTAssertEqual(part.number?.points, [2, 4])
    }

    func testTheArrowsScrollASheetWithNothingToSelect() throws {
        let sheet = try panel("text=mac\nvalue=This Mac\ndetail=100%\n\ntext=swap\nvalue=Swap\ndetail=0 MB\n")

        XCTAssertTrue(sheet.scrollsByArrows)
    }

    func testTheArrowsDoNotScrollASheetWithAPartToSelect() throws {
        let sheet = try panel("text=mac\nvalue=This Mac\n\nfield=key\ntype=shortcut\nvalue=ctrl+space\n")

        XCTAssertFalse(sheet.scrollsByArrows)
    }

    func testTheSelectionSurvivesANewAnswerAndMovesOnWhenThePartEnds() throws {
        var sheet = try panel("field=key\ntype=shortcut\nvalue=ctrl+space\n")
        sheet.moveLine(by: 1)

        sheet.take(Frame(text: "field=key\ntype=shortcut\nvalue=option+space\n".placed), answering: sheet.generation)
        XCTAssertEqual(sheet.selectedPart?.id, "key")

        sheet.take(Frame(text: "field=wifi\ntype=bool\nvalue=true\n".placed), answering: sheet.generation)
        XCTAssertEqual(sheet.selectedPart?.id, "wifi")
    }

    func testAClearedSelectionGoesBackToTheFirstPart() throws {
        var sheet = try panel("field=key\ntype=shortcut\nvalue=ctrl+space\n\nfield=wifi\ntype=bool\nvalue=true\n")
        sheet.moveLine(by: 1)

        sheet.clearSelection()

        XCTAssertEqual(sheet.selectedPart?.id, "key")
    }

    func testANumberShowsItsValueLargeWithItsTitleAsTheLabel() throws {
        let part = try XCTUnwrap(Frame(text: "frame=\nclass=gap-inner\n\nnumber=cpu\nvalue=42%\ntitle=CPU\n").parts.first)

        XCTAssertEqual(part.number?.text, "42%")
        XCTAssertEqual(part.title, "CPU")
        XCTAssertEqual(MetricValue(output: Frame(text: "number=cpu\nvalue=42%\ntitle=CPU\n".placed)), MetricValue(title: "42%", detail: "CPU", number: .of("value=42%")))
    }

    func testTheTypeOfAChoicePicksItsFormAndColorLinesAloneDoNot() throws {
        let options = "option=a\nparent=c\ntitle=A\n\noption=b\nparent=c\ntitle=B\n"
        let list = try XCTUnwrap(Frame(text: "frame=\nclass=gap-inner\n\nfield=c\ntype=choice\nvariant=list\nvalue=a\n\n" + options).parts.first)
        let colored = try XCTUnwrap(Frame(text: "frame=\nclass=gap-inner\n\nfield=c\ntype=choice\ncolor=#ff0000\nvalue=a\n\n" + options).parts.first)
        let swatches = try XCTUnwrap(Frame(text: "frame=\nclass=gap-inner\n\nfield=c\ntype=choice\nvariant=swatches\nvalue=red\n\noption=red\nparent=c\ncolor=#ff0000\n\noption=green\nparent=c\ncolor=#00ff00\n").parts.first)
        var sheet = try XCTUnwrap(SheetParts(output: Frame(text: "frame=\nclass=gap-inner\n\nfield=c\ntype=choice\nvariant=list\nvalue=a\n\n" + options)))

        XCTAssertEqual(list.control, .list([.init(id: "a", title: "A"), .init(id: "b", title: "B")], value: "a"))
        XCTAssertEqual(colored.control, .menu([.init(id: "a", title: "A"), .init(id: "b", title: "B")], value: "a"))
        XCTAssertEqual(swatches.control, .swatches([.init(id: "red", title: "red", color: "#ff0000"), .init(id: "green", title: "green", color: "#00ff00")], value: "red"))
        sheet.take(Frame(text: "frame=\nclass=gap-inner\n\nfield=c\ntype=choice\nvariant=list\nvalue=a\n\noption=a\nparent=c\ntitle=A\n"), answering: sheet.generation)
        XCTAssertEqual(sheet.parts.first?.control, .list([.init(id: "a", title: "A")], value: "a"))
    }

    func testAnIconDrawsOnlyOnAButtonAndARoundButtonComesFromItsClass() throws {
        let parts = try panel("""
        button=round
        class=rounded-full
        icon=star

        button=boxed
        icon=star

        button=titled
        class=rounded-full
        title=Star
        icon=😀

        text=glyph
        icon=😀

        field=file
        type=bool
        icon=~/Desktop
        """).parts

        XCTAssertEqual(parts.map(\.press), [.round(.symbol("star")), .line, .line, .none, .none])
        XCTAssertEqual(parts.map(\.icon), [nil, .symbol("star"), .glyph("😀"), nil, nil])
    }

    func testTheClassesOfAPartChooseTheLookOfItsBox() throws {
        let looks = ["bg-accent", "bg-good", "bg-warn", "bg-bad", "rounded-full", "bg-transparent", "bg-tile", "bg-tile hover:bg-accent", "rounded-inner"].map { classes in
            Frame(text: "frame=\nclass=gap-inner\n\nbutton=b\ntitle=B\nclass=\(classes)\n").tree.look(of: "b")
        }

        XCTAssertEqual(looks, [.strong, .tone(.good), .tone(.warn), .tone(.bad), .chip, .bare, .tile, .tile, nil])
        XCTAssertEqual(SpotPart.Look(style: Style(classes: "bg-tile hover:bg-accent").resolved(for: [.sheet, .hover])), .strong)
    }

    func testALookOrAnAlignKeyIsAnUnknownKey() {
        XCTAssertEqual(FrameCheck(text: "frame=\nclass=gap-inner\n\nbutton=a\ntitle=A\nlook=strong\nalign=right\n").partFaults, [
            "the part a has an unknown key: look", "the part a has an unknown key: align"
        ])
    }

    func testASwitchWithATickLookKeepsItsValue() throws {
        let part = try XCTUnwrap(Frame(text: "field=done\ntype=bool\ntitle=Call mom\nvalue=true\nvariant=tick\n".placed).parts.first)

        XCTAssertTrue(part.isTick)
        XCTAssertEqual(part.control, .toggle(true))
        XCTAssertEqual(FrameCheck(text: "field=done\ntype=bool\nvalue=true\nvariant=tick\n".placed).partFaults, [])
    }


    private let treeForm = """
    frame=
    class=gap-inner

    field=name
    title=Name
    value=Ada

    box=foot
    class=flex-row gap-inner

    field=wifi
    type=bool
    parent=foot
    title=Wi-Fi
    value=true

    field=look
    type=choice
    parent=foot
    value=a

    option=a
    parent=look
    title=A

    button=save
    parent=foot
    title=Save

    number=battery
    value=84
    max=100
    """

    private let treeList = """
    frame=
    class=gap-inner

    field=find
    variant=search

    button=top
    title=Top

    box=list
    role=list

    item=a
    parent=list
    title=Apple

    item=b
    parent=list
    title=Banana

    button=forget
    parent=list
    title=Forget
    shortcut=cmd+f

    button=add
    title=Add
    """

    func testAWrittenTreeTakesTheBlocksInsideItsItemsAsTheItemsAndItsButtonsThereAsActions() throws {
        let output = Frame(text: treeList)
        let sheet = try XCTUnwrap(SheetParts(output: output))

        XCTAssertEqual(output.items.map(\.run), ["a", "b"])
        XCTAssertEqual(output.items.map(\.place), [nil, nil])
        XCTAssertEqual(output.actions.map(\.id), ["forget"])
        XCTAssertEqual(output.parts.map(\.id), ["top", "add"])
        XCTAssertEqual(output.search, .local)
        XCTAssertTrue(sheet.showsRows)
        XCTAssertEqual(output.tree.node("list")?.style.grows, true)
    }

    func testTheFocusOfAWrittenTreeFollowsItsLinesAndARowIsOneLine() throws {
        var sheet = try XCTUnwrap(SheetParts(output: Frame(text: treeForm)))

        XCTAssertEqual(sheet.focusOrder.map(\.id), ["name", "wifi", "look", "save"])
        XCTAssertTrue(sheet.takesArrows)
        XCTAssertEqual(sheet.selectedPart?.id, "name")
        XCTAssertTrue(sheet.moveLine(by: 1))
        XCTAssertEqual(sheet.selectedPart?.id, "wifi")
        sheet.move(by: 2)
        XCTAssertEqual(sheet.selectedPart?.id, "save")
        XCTAssertTrue(sheet.moveLine(by: -1))
        XCTAssertEqual(sheet.selectedPart?.id, "name")
        XCTAssertFalse(sheet.moveLine(by: -1))
    }

    func testAJumpAlongALineStopsAtItsFirstAndItsLastPart() throws {
        var sheet = try XCTUnwrap(SheetParts(output: Frame(text: treeForm)))
        XCTAssertTrue(sheet.moveLine(by: 1))

        sheet.move(by: 1, toEdge: true)
        let last = sheet.selectedPart?.id
        sheet.move(by: -1, toEdge: true)

        XCTAssertEqual(last, "save")
        XCTAssertEqual(sheet.selectedPart?.id, "wifi")
    }

    func testAFocusLineFollowsTheRowThatTheSheetResolves() throws {
        let text = "frame=\nclass=gap-inner\n\nbox=foot\nclass=sheet:flex-row card:flex-col\n\nfield=wifi\ntype=bool\nparent=foot\nvalue=true\n\nbutton=save\nparent=foot\ntitle=Save\n"
        var sheet = try XCTUnwrap(SheetParts(output: Frame(text: text)))

        XCTAssertEqual(sheet.selectedPart?.id, "wifi")
        sheet.move(by: 1)
        XCTAssertEqual(sheet.selectedPart?.id, "save")
        XCTAssertFalse(sheet.moveLine(by: -1))
    }
}
