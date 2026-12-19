import XCTest
@testable import OpenspotCore

final class CardFaceTests: XCTestCase {
    private let clock = """
    frame=
    class=gap-inner

    box=top
    class=hidden wide:flex large:flex menubar:flex flex-row gap-inner

    text=time
    parent=top
    class=menubar:flex
    value=14:20

    field=power
    type=bool
    parent=top
    class=menubar:hidden
    title=Alarm
    value=false

    text=date
    class=hidden large:flex
    value=Sunday
    """

    func testACardDrawsOnlyTheNodesThatShowOnItsSize() {
        let face = Frame(text: clock).face

        XCTAssertFalse(face.draws(on: .small))
        XCTAssertTrue(face.draws(on: .wide))
        XCTAssertEqual(face.shown(in: Style.Variant.card(.wide)), ["top", "time", "power"])
        XCTAssertEqual(face.shown(in: Style.Variant.card(.large)), ["top", "time", "power", "date"])
        XCTAssertEqual(face.parts.map(\.id), ["time", "power", "date"])
    }

    func testABlockHiddenOnTheCardLeavesTheCardToItsHead() {
        let frame = Frame(text: "frame=\ndetail=node · 98%\n\nbox=list\nrole=list\n\nitem=a\nparent=list\ntitle=A\n\nbox=foot\nclass=card:hidden\n\nbutton=kill\nparent=foot\ntitle=Kill\n")

        XCTAssertFalse(frame.face.draws(on: .wide))
        XCTAssertFalse(frame.face.draws(on: .small))
    }

    func testACardWiderThanFourColumnsDrawsAsTheFourColumnCardOfItsHeight() {
        let face = Frame(text: clock).face

        XCTAssertEqual(face.shown(in: Style.Variant.card(SpotSize(columns: 8, rows: 2))), face.shown(in: Style.Variant.card(.large)))
        XCTAssertEqual(Style.Variant.card(SpotSize(columns: 6, rows: 1)), Style.Variant.card(.strip))
    }

    func testTheBarLayoutNamesTheValueThatTheMenuBarShows() {
        let output = Frame(text: clock)

        XCTAssertTrue(output.hasBar)
        XCTAssertEqual(MetricValue(output: output.barred)?.title, "14:20")
        XCTAssertEqual(output.value?.value("text"), "time")
    }

    func testWithNoNameTheOnlyValueStandsForTheSpotAndTwoStandForNone() {
        XCTAssertEqual(MetricValue(output: Frame(text: "text=a\nvalue=A\n\nbutton=b\ntitle=B\n"))?.title, "A")
        XCTAssertNil(Frame(text: "text=a\nvalue=A\n\ntext=b\nvalue=B\n").value)
    }

    func testOnlyASwitchThatTheCardPlacesAloneSaysWhetherTheCardIsOn() {
        let state = { (text: String) in SpotState(output: Frame(text: text), header: SpotState(title: "Clock")).on }
        XCTAssertEqual(state("field=power\ntype=bool\nvalue=true\nclass=card:flex\n"), true)
        XCTAssertNil(state("on=true\ndetail=Awake\n"))
        XCTAssertNil(state("field=power\ntype=bool\nvalue=true\n"))
        XCTAssertNil(state("field=power\ntype=bool\nvalue=true\n\ntext=a\nvalue=A\n"))
        XCTAssertNil(state("field=power\ntype=bool\nvalue=true\n\ntext=bar\nvalue=Bar\n"))
        XCTAssertNil(state("frame=\nmain=power\n\nfield=power\ntype=bool\nvalue=true\n\ntext=bar\nvalue=Bar\n"))
        XCTAssertNil(SpotState(title: "Clock").taking(Frame(text: "frame=\nmain=power\n\nfield=power\ntype=bool\nvalue=true\n\ntext=bar\nvalue=Bar\n")).on)
    }

    func testTheCardNeverTakesTheWordsOfTheSwitchItPlaces() {
        let state = SpotState(output: Frame(text: "field=power\ntype=bool\ntitle=Power\ndetail=On\nvalue=true\nclass=card:flex\n"), header: SpotState(title: "Clock", subtitle: "Here"))

        XCTAssertEqual(state.title, "Clock")
        XCTAssertEqual(state.subtitle, "Here")
        XCTAssertEqual(state.control, "power")
    }

    func testTheOneControlRowThatACardPlacesStartsWithTheIconOfTheSpot() throws {
        let spot = Spot(id: "focus", name: "Focus", url: URL(fileURLWithPath: "/none/focus.sh"), icon: .symbol("moon.fill"), triggers: .panel)
        let icon = { (text: String, id: String) in try spot.state(of: Frame(text: text)).face.node(id)?.part?.icon }

        XCTAssertEqual(try icon("frame=\nactive=true\n\nfield=focus\ntype=bool\ntitle=Focus\nvalue=true\nclass=hidden strip:flex large:flex\n", "focus"), .symbol("moon.fill"))
        XCTAssertEqual(try icon("field=focus\ntype=bool\ntitle=Focus\nicon=bell\nvalue=true\nclass=card:flex\n", "focus"), .symbol("moon.fill"))
        XCTAssertNil(try icon("field=focus\ntype=bool\ntitle=Focus\nvalue=true\nclass=card:flex\n\ntext=a\nvalue=A\nclass=card:flex\n", "focus"))
    }

    func testTheOneValueBlockOutsideTheItemsIsTheValueOfTheCard() {
        let outputCheck = FrameCheck(text: "frame=\nclass=gap-inner\n\nfield=power\ntype=bool\nvalue=true\n\nbox=list\nrole=list\n\nitem=bar\nparent=list\ntitle=Bar\n")
        let output = outputCheck.output
        XCTAssertEqual(output.value?.value("field"), "power")
        XCTAssertEqual(outputCheck.partFaults, [])
    }

    func testAChangeOnTheCardShowsBeforeTheAnswer() {
        let state = SpotState(output: Frame(text: clock), header: SpotState(title: "Clock"))

        XCTAssertEqual(state.setting("true", of: "power").face.parts.first { $0.id == "power" }?.control, .toggle(true))
    }

    func testAnAnswerThatDrawsALargeCardIsOneCardWhosePressSendsItsValue() {
        let answer = Frame(text: """
        frame=

        number=answer
        class=large:flex
        value=1234.5
        display=1,234.5
        """)

        XCTAssertEqual(answer.answers.map(\.run), ["1234.5"])
        XCTAssertEqual(answer.answers.first?.title, "1,234.5")
        XCTAssertEqual(answer.answers.first?.card?.face.answerSize, .large)
        XCTAssertEqual(answer.answers.first?.card?.face.parts.last?.number?.text, "1,234.5")
    }

    func testAnAnswerCardTakesTheWordForEnterFromItsPressButton() {
        let answer = Frame(text: "frame=\n\nnumber=a\nclass=large:flex\nvalue=14\n\nbutton=press\ntitle=Copy\nscope=spot\n")

        XCTAssertEqual(answer.answers.first?.openTitle, "Copy")
    }

    func testANumberDrawsItsUnitFaintWhereItShows() {
        let price = Frame(text: "frame=\nclass=gap-inner\n\nnumber=a\nvalue=13.46\ndisplay=$13.46\nunit=$\n").parts.first
        let plain = Frame(text: "frame=\nclass=gap-inner\n\nnumber=a\nvalue=14\n").parts.first

        XCTAssertEqual(price?.numberPieces.map(\.text), ["$", "13.46"])
        XCTAssertEqual(price?.numberPieces.map(\.isUnit), [true, false])
        XCTAssertEqual(plain?.numberPieces.map(\.text), ["14"])
        XCTAssertEqual(FrameCheck(text: "number=a\nvalue=1\nunit=kg\n").partFaults, [])
    }

    func testTheFirstValueLeadsAnAnswerAndOnlyAFullWidthDrawingGivesItASize() {
        let noMain = Frame(text: "frame=\n\nnumber=a\nclass=strip:flex\nvalue=1\n\nnumber=b\nclass=strip:flex\nvalue=2\n\nbox=list\nrole=list\n\nitem=r\nparent=list\ntitle=R\n")
        let wide = Frame(text: "frame=\n\nnumber=a\nclass=wide:flex\nvalue=1\n\nbox=list\nrole=list\n\nitem=r\nparent=list\ntitle=R\n")
        let strip = Frame(text: "frame=\n\nnumber=a\nclass=strip:flex\nvalue=1\n")

        XCTAssertEqual(noMain.answers.map(\.run), ["1"])
        XCTAssertNil(wide.answers.first?.card?.face.answerSize)
        XCTAssertEqual(strip.answers.first?.card?.face.answerSize, .strip)
    }
}
