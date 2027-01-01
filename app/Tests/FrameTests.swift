import XCTest
@testable import OpenspotCore

final class FrameTests: XCTestCase {
    func testALoadSkipsAKeyThatItsKindDoesNotTake() {
        let frame = Frame(text: "frame=\nclass=gap-inner\n\ntext=a\ntitle=Old\nvalue=New\n\nbox=b\nvalue=Group\n")

        XCTAssertEqual(frame.tree.node("a")?.title, "New")
        XCTAssertNil(frame.tree.node("a")?.block.value("title"))
        XCTAssertNil(frame.tree.node("b")?.block.value("value"))
        XCTAssertEqual(frame.unknownKeys, ["title on a text", "value on a box"])
    }

    func testAHeadCarriesOtherSheetsEachAsAWholeFrameByItsRoute() {
        let frame = Frame(text: "frame=\nsheet=frame=week\\n\\nitem=a\\ntitle=A\\\\nB\nsheet=frame=month\\n\\nitem=b\\ntitle=B\n\nitem=now\ntitle=Now\n")

        XCTAssertEqual(frame.items.map(\.title), ["Now"])
        XCTAssertEqual(frame.sheets.map(\.route), ["week", "month"])
        XCTAssertEqual(frame.sheets.map { $0.frame.items.map(\.title) }, [["A\nB"], ["B"]])
        XCTAssertNil(frame.root?.value("sheet"))
    }

    func testACarriedSheetWithNoRouteIsLeftOutAndACheckSaysSo() {
        let text = "frame=\nsheet=frame=\\n\\nitem=a\\ntitle=A\nsheet=item=b\\ntitle=B\n\nitem=now\ntitle=Now\n"

        XCTAssertEqual(Frame(text: text).sheets, [])
        XCTAssertEqual(FrameCheck(text: text).partFaults, Array(repeating: "a sheet of the root names no route. Start it with frame=<route>", count: 2))
    }

    func testACheckReadsEachCarriedSheetAndCountsThem() {
        let faulty = "frame=\nsheet=frame=week\\n\\ntext=a\\ntitle=A\\nvalue=B\n\nitem=now\ntitle=Now\n"
        let many = "frame=\n" + (1...17).map { "sheet=frame=\($0)\\n\\nitem=a\\ntitle=A\n" }.joined() + "\nitem=now\ntitle=Now\n"

        XCTAssertEqual(FrameCheck(text: faulty).partFaults, ["in the sheet week, the part a has an unknown key: title"])
        XCTAssertEqual(FrameCheck(text: many).partFaults, ["the root has 17 sheets, and takes 16 at most"])
        XCTAssertEqual(Frame(text: many).sheets.count, 16)
    }

    func testAPressButtonTitlesReturnAsAnOpenButtonDoes() {
        let text = "button=press\ntitle=Copy\nclose=false\n\nitem=a\ntitle=A\n"
        let frame = Frame(text: text)

        XCTAssertEqual(frame.openTitle, "Copy")
        XCTAssertEqual(frame.pick, .stay)
        XCTAssertTrue(frame.actions.isEmpty)
        XCTAssertEqual(FrameCheck(text: text).partFaults, [])
        XCTAssertEqual(Frame(text: "").pick, .close)
    }

    func testSortsBlocksByTheKeyThatSaysWhatTheyAre() {
        let output = Frame(text: """
        frame=
        title=Caffeinate

        button=copy
        title=Copy
        shortcut=cmd+return
        close=true

        item=/Applications/Safari.app
        title=Safari
        detail=Browser
        icon=/Applications/Safari.app

        item=off
        title=Off
        icon=power
        """)

        XCTAssertEqual(output.root?.value("title"), "Caffeinate")
        XCTAssertEqual(output.items, [
            SpotItem(title: "Safari", subtitle: "Browser", run: "/Applications/Safari.app", picture: .file("/Applications/Safari.app")),
            SpotItem(title: "Off", run: "off", picture: .symbol("power"))
        ])
        XCTAssertEqual(output.actions, [CommandAction(id: "copy", title: "Copy", key: ActionKey(text: "cmd+return"), after: .close)])
        XCTAssertEqual(output.errors, [])
    }

    func testTheFirstKeyOfABlockNamesItsKind() {
        let output = Frame(text: "frame=\ntitle=Places\n\ndetail=Late\nitem=kyiv\ntitle=Kyiv\n\nitem=lviv\ntitle=Lviv\n")

        XCTAssertEqual(output.items.map(\.run), ["lviv"])
        XCTAssertEqual(output.errors, ["detail=Late"])
    }

    func testABlockOfAnUnknownKindBeforeTheRootIsSkippedAndReported() {
        let output = Frame(text: "badge=new\ntitle=New\n\nframe=\ntitle=Mine\n\nitem=a\ntitle=A\n")
        let alone = Frame(text: "badge=new\ntitle=New\n")

        XCTAssertEqual(output.root?.value("title"), "Mine")
        XCTAssertEqual(output.items.map(\.run), ["a"])
        XCTAssertTrue(output.isPicture)
        XCTAssertEqual(output.errors, ["badge=new"])
        XCTAssertNil(alone.root)
        XCTAssertFalse(alone.isPicture)
        XCTAssertEqual(alone.errors, ["badge=new"])
    }

    func testABlockThatStartsWithAKeyOfTheRootButNotFrameIsAnUnknownKind() {
        let output = Frame(text: "title=Mine\nclass=gap-inner\n\ntoast=Saved\n\nitem=a\ntitle=A\n")

        XCTAssertNil(output.root)
        XCTAssertNil(output.perLine)
        XCTAssertEqual(output.items.map(\.run), ["a"])
        XCTAssertEqual(output.errors, ["title=Mine", "toast=Saved"])
    }

    func testTheRootIsTheBlockThatStartsWithFrameAtAnyPlaceAndItsRouteMayBeEmpty() {
        let first = Frame(text: "frame=\ntitle=Mine\n\nbox=list\nrole=list\nrecents=false\n\nitem=a\nparent=list\ntitle=A\n")
        let after = Frame(text: "item=a\nparent=list\ntitle=A\n\nframe=photo/12\n\nbox=list\nrole=list\nrecents=false\n")

        XCTAssertEqual(first.root?.value("title"), "Mine")
        XCTAssertTrue(Frame(text: "text=a\nvalue=A\n").keepsRecent)
        XCTAssertFalse(first.keepsRecent)
        XCTAssertFalse(after.keepsRecent)
        XCTAssertEqual(after.items.map(\.run), ["a"])
        XCTAssertEqual(first.errors + after.errors, [])
    }

    func testReadsEachKeyOfAnAction() {
        let output = Frame(text: """
        button=new
        title=New
        shortcut=cmd+n
        scope=spot

        button=delete
        title=Delete
        confirm=Delete this?
        """)

        XCTAssertEqual(output.actions, [
            CommandAction(id: "new", title: "New", key: ActionKey(text: "cmd+n"), scope: .spot, after: .close),
            CommandAction(id: "delete", title: "Delete", after: .close, confirm: "Delete this?")
        ])
    }

    func testAnActionWithAnUnknownScopeIsAFaultThatNamesTheScopes() {
        let unknownCheck = FrameCheck(text: "button=c\ntitle=C\nscope=world\n")
        let unknown = unknownCheck.output

        XCTAssertEqual(unknownCheck.partFaults, ["the button c has an unknown scope: world. Use item or spot"])
        XCTAssertEqual(unknown.errors, [])
    }

    func testReportsARowWithNoIdAndABlockThatSaysNothing() {
        let output = Frame(text: "item=\ndetail=x\n\nnot an item\n\nitem=1\ntitle=Kept\n")

        XCTAssertEqual(output.errors, ["item=", "not an item"])
        XCTAssertEqual(output.items.map(\.title), ["Kept"])
    }

    func testASecondBlockOfTheSpotIsReported() {
        XCTAssertEqual(Frame(text: "frame=\ntitle=One\n\nframe=\ntitle=Two\n").errors, ["frame="])
    }

    func testALaterItemWithTheIdOfAnEarlierOnePatchesIt() {
        let items = Frame(text: "item=same\ntitle=One\ndetail=First\n\nitem=other\n\nitem=same\ntitle=Two\n").items

        XCTAssertEqual(items.map(\.title), ["Two", "other"])
        XCTAssertEqual(items.first?.subtitle, "First")
    }

    func testNoOutputIsNothing() {
        XCTAssertEqual(Frame(text: ""), Frame(text: "\n\n"))
        XCTAssertNil(Frame(text: "").root)
    }

    func testWhatItPrintsDecidesTheKindOfSpot() {
        XCTAssertEqual(Frame(text: "").kind, .list)
        XCTAssertEqual(Frame(text: "frame=\ntitle=Hi\n").kind, .list)
        XCTAssertEqual(Frame(text: "field=power\ntype=bool\nvalue=true\n").kind, .list)
        XCTAssertEqual(Frame(text: "field=power\ntype=bool\nvalue=true\nclass=card:flex\n").kind, .toggle)
        XCTAssertEqual(Frame(text: "field=power\ntype=bool\nvalue=true\nclass=card:flex\n\nbutton=new\ntitle=New\n").kind, .toggle)
        XCTAssertEqual(Frame(text: "field=volume\ntype=number\nvariant=slider\nvalue=7\nclass=card:flex\n").kind, .slider)
        XCTAssertEqual(Frame(text: "field=power\ntype=bool\nvalue=true\n\ntext=a\nvalue=A\n").kind, .list)
        XCTAssertEqual(Frame(text: "button=new\ntitle=New\n").kind, .list)
    }

    func testWhatItPrintsDecidesTheKindOfMetric() throws {
        func kind(_ text: String) throws -> MetricKind {
            try XCTUnwrap(MetricValue(output: Frame(text: text))).kind
        }

        XCTAssertEqual(try kind("item=m\ntitle=3\n"), .value)
        XCTAssertEqual(try kind("item=m\ntitle=3\nicon=star\ncolor=good\n"), .value)
        XCTAssertEqual(try kind("item=m\ntitle=Up\ncolor=good\n"), .status)
        XCTAssertEqual(try kind("number=m\nvalue=84\nmax=100\nunit=%\nvariant=ring\n"), .gauge)
        XCTAssertEqual(try kind("number=m\nvariant=series\nvalue=1\nvalue=2\n"), .trend)
        XCTAssertEqual(try kind("item=Build\n\nitem=Test\n"), .rows)
    }

    func testASeriesReadsItsBarsFromItsValue() throws {
        let value = try XCTUnwrap(MetricValue(output: Frame(text: "number=m\nvariant=series\nmax=10\nvalue=1\nvalue=2\n")))

        XCTAssertEqual(value.kind, .trend)
        XCTAssertEqual(value.number?.points, [1, 2])
        XCTAssertNil(value.number?.fill)
    }

    func testRowsCountThemselvesUnlessATitleIsPrinted() throws {
        let rows = "item=One\ndetail=2m\ncolor=bad\n\nitem=Two\n"

        let counted = try XCTUnwrap(MetricValue(output: Frame(text: rows)))
        let titled = try XCTUnwrap(MetricValue(output: Frame(text: "frame=\nclass=gap-inner\n\ntext=m\nvalue=Many\n\nbox=list\nrole=list\n\nitem=One\nparent=list\n\nitem=Two\nparent=list\n")))

        XCTAssertEqual(counted.title, "2")
        XCTAssertEqual(counted.rows, [.init(title: "One", detail: "2m", tone: .bad), .init(title: "Two")])
        XCTAssertEqual(titled.title, "Many")
    }

    func testPrintingNothingHidesAMetric() {
        XCTAssertEqual(MetricValue(output: Frame(text: ""))?.isHidden, true)
        XCTAssertEqual(MetricValue(output: Frame(text: "button=copy\ntitle=Copy\n"))?.isHidden, true)
    }

    func testAReadingOfRowsCountsZeroWhenThereIsNothingToShow() throws {
        var reading = MetricReading(label: "Agents")
        reading.take(try XCTUnwrap(MetricValue(output: Frame(text: "item=One\n\nitem=Two\n"))))
        reading.take(try XCTUnwrap(MetricValue(output: Frame(text: ""))))

        XCTAssertEqual(reading.kind, .rows)
        XCTAssertEqual(reading.value?.title, "0")
        XCTAssertNil(MenuBarMark(reading: reading))
    }

    func testAPrintedSymbolBeatsTheHeader() {
        XCTAssertEqual(MetricReading(label: "A", headerSymbol: "star").symbol, "star")
        XCTAssertEqual(MetricReading(label: "A", headerSymbol: "star", value: MetricValue(title: "1", symbol: "moon")).symbol, "moon")
    }

    func testAFormHasOneBlockForEachField() {
        let form = ItemForm(output: Frame(text: """
        form=
        title=New

        field=text
        title=Text
        variant=multiline
        value=one\\ntwo
        required=true
        placeholder=Say it

        field=name
        title=Name
        """))

        XCTAssertEqual(form, ItemForm(title: "New", fields: [
            .init(name: "text", label: "Text", type: .multiline, value: "one\ntwo", required: true, placeholder: "Say it"),
            .init(name: "name", label: "Name")
        ]))
    }

    func testAFormNeedsTypeFormATitleAndALabelForEachField() {
        XCTAssertNotNil(ItemForm(output: Frame(text: "form=\ntitle=New\n\nfield=a\ntitle=A\n")))
        XCTAssertNil(ItemForm(output: Frame(text: "frame=\ntitle=New\n\nfield=a\ntitle=A\n")))
        XCTAssertNil(ItemForm(output: Frame(text: "form=\n\nfield=a\ntitle=A\n")))
        XCTAssertNil(ItemForm(output: Frame(text: "form=\ntitle=New\n\nfield=a\n")))
        XCTAssertEqual(Frame(text: "form=\ntitle=New\n\nfield=a\ntitle=A\n").errors, [])
    }

    func testARowReadsEachKeyword() {
        let output = Frame(text: "item=😀\ntitle=grinning face\nkeywords=happy, glad\nkeywords=big smile\nkeywords=\n")

        XCTAssertEqual(output.items.first?.keywords, ["happy, glad", "big smile"])
    }

    func testCardAndPadLinesDrawNothing() throws {
        let output = Frame(text: "frame=\nclass=gap-inner\ncard=a\npad=7 8 9\n\ntext=a\nvalue=A\n")

        XCTAssertEqual(output.parts.map(\.id), ["a"])
        XCTAssertEqual(output.tree.children, ["a"])
    }

    func testABlockThatNamesAKindOfTheAppItselfIsUnreadable() {
        let outputCheck = FrameCheck(text: "gauge=g\nvalue=1\n\nslider=s\nvalue=4\n\nhotkey=k\nvalue=ctrl+k\n")
        let output = outputCheck.output

        XCTAssertEqual(output.parts, [])
        XCTAssertEqual(outputCheck.sheetFaults.filter { $0.hasPrefix("cannot read the block") }, [
            "cannot read the block that starts: gauge=g",
            "cannot read the block that starts: slider=s",
            "cannot read the block that starts: hotkey=k"
        ])
    }

    func testARowDrawsItsOwnKeys() throws {
        let output = Frame(text: "item=r\ntitle=R\ndata.as=big\ndata.name=Big\n")

        let row = try XCTUnwrap(output.items.first)
        XCTAssertEqual(row, SpotItem(title: "R", run: "r", fields: [.init(key: "data.as", value: "big"), .init(key: "data.name", value: "Big")]))
    }

    func testANumberWithAMaxFillsAFieldTypeIsItsInputAndAnOldKindIsReported() throws {
        let output = Frame(text: "frame=\nclass=gap-inner\n\nnumber=g\nvalue=50\nmax=100\n\nfield=s\ntype=number\nvariant=slider\nvalue=40\n\nfield=k\ntype=shortcut\nvalue=ctrl+k\n\nfield=t\ntype=bool\nvariant=tick\n\nfield=w\ntype=bool\nlook=tick\n\ngauge=old\nvalue=1\n")

        XCTAssertEqual(try XCTUnwrap(output.parts.first?.number).fill, 0.5)
        XCTAssertEqual(output.parts.dropFirst().map(\.control), [.slider(level: 40, min: 0, max: 100), .shortcut("ctrl+k"), .toggle(false), .toggle(false)])
        XCTAssertEqual(output.parts.map(\.isTick), [false, false, false, true, false])
        XCTAssertEqual(output.errors, ["gauge=old"])
    }

    func testASwitchItemIsAToggleThatShowsWhetherItIsOn() {
        let items = Frame(text: "field=on\ntype=bool\nvalue=true\n\nfield=off\ntype=bool\nvalue=false\n\nitem=picked\nchecked=true\n\nitem=plain\n").items

        XCTAssertEqual(items.map(\.isToggle), [true, true, false, false])
        XCTAssertEqual(items.map(\.isOn), [true, false, true, false])
        XCTAssertEqual(Frame(text: "item=apps\ntitle=Apps\non=true\n").items.first?.isOn, false)
    }


    func testAnItemInAGridShowsItsWordsUnlessItsClassHidesThem() {
        let output = Frame(text: "box=list\nrole=list\nclass=grid grid-cols-3\n\nitem=a\nparent=list\ntitle=A\n\nitem=b\nparent=list\ntitle=B\nclass=sr-only\n")

        XCTAssertEqual(output.items.map(\.showsWords), [true, false])
    }

    func testTheFirstValueOfTheFrameLeadsWhenTheCardShowsMoreThanOne() {
        let blocks = "number=memory\nvalue=40\nclass=card:flex menubar:flex\n\nnumber=cpu\nvalue=12\nclass=card:flex menubar:flex\n"
        let check = FrameCheck(text: "frame=\n\n" + blocks)

        XCTAssertEqual(check.output.value?.value("number"), "memory")
        XCTAssertEqual(check.output.barred.value?.value("number"), "memory")
        XCTAssertEqual(check.partFaults, [])
    }

    func testAButtonStaysWhenItsActionInTheSpotTomlDoes() {
        let stays = Manifest(text: "[actions.ask]\nclose = false\n", folder: "a.spot").actions
        let text = "button=ask\ntitle=Ask\n\nbutton=go\ntitle=Go\naction=ask\n\nbutton=shut\ntitle=Shut\n\nbutton=close\ntitle=Close\naction=ask\nclose=true\n"
        let actions = Frame(text: text, declared: stays).actions

        XCTAssertEqual(actions.filter { $0.after == .stay }.map(\.title), ["Ask", "Go"])
    }

    func testAButtonTakesTheConfirmOfItsActionUnlessItPrintsItsOwn() {
        let text = "button=wipe\ntitle=Wipe\n\nbutton=one\ntitle=One\naction=wipe\nconfirm=Wiping one.\n"
        let declared = Manifest(text: "[actions.wipe]\nconfirm = 'Wiping all.'\n", folder: "a.spot").actions
        let frame = Frame(text: text, declared: declared)

        XCTAssertEqual(frame.actions.map(\.confirm), ["Wiping all.", "Wiping one."])
        XCTAssertEqual(["wipe", "one"].map(frame.tree.confirm), ["Wiping all.", "Wiping one."])
    }

    func testASecondButtonWithTheIdOfAScopedButtonChangesIt() {
        let output = Frame(text: "button=rename\ntitle=Rename\nscope=spot\n\nbutton=rename\ntitle=Rename it\n")

        XCTAssertEqual(output.actions.map(\.title), ["Rename it"])
    }
}
