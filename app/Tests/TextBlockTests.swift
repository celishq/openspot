import XCTest
@testable import OpenspotCore

final class TextBlockTests: XCTestCase {
    func testPatchingALongListReadsTheIdOfEachBlockAFewTimes() {
        let blocks = (0..<2000).map { TextBlock(fields: [.init(key: "item", value: "r\($0)")]) } + [TextBlock(fields: [.init(key: "item", value: "r7"), .init(key: "title", value: "Seven")])]
        var reads = 0

        let merged = TextBlock.patching([], with: blocks) { block in
            reads += 1
            return block.value("item")
        }

        XCTAssertEqual(merged.count, 2000)
        XCTAssertEqual(merged[7].value("title"), "Seven")
        XCTAssertLessThan(reads, 3 * blocks.count)
    }

    func testABlankLineOrALineOfWhiteSpaceEndsABlock() {
        for text in ["title=One\n\n\ntitle=Two\n", "title=One\n \t\u{00A0}\r\ntitle=Two"] {
            XCTAssertEqual(TextBlock.blocks(in: text).map { $0.value("title") }, ["One", "Two"], text)
        }
    }

    func testALineReadsItsValue() {
        let cases: [(name: String, text: String, key: String, value: String?)] = [
            ("a backslash at the end stays", "a=one\\", "a", "one\\"),
            ("a lone backslash stays", "a=\\", "a", "\\"),
            ("a backslash that escapes nothing stays", "a=\\t", "a", "\\t"),
            ("the characters around an escape stay", #"é=ñ\n日本\\語"#, "é", "ñ\n日本\\語"),
            ("a line splits at its first equals", "run=a=b", "run", "a=b"),
            ("an empty value counts as no value", "detail=\ntitle=One", "detail", nil),
            ("the escapes give a new line and a backslash", #"text=one\ntwo\\n\t"#, "text", "one\ntwo\\n\\t"),
            ("a carriage return ends a line too", "title=One\r\ndetail=Two\r\n", "title", "One")
        ]

        for test in cases {
            XCTAssertEqual(TextBlock.blocks(in: test.text)[0].value(test.key), test.value, test.name)
        }
    }

    func testALineWithNoKeyIsSkipped() {
        let block = TextBlock.blocks(in: "nonsense\n=x\ntitle=Kept")[0]

        XCTAssertEqual(block.fields, [.init(key: "title", value: "Kept")])
    }

    func testTheTextKeepsEveryValueExactly() {
        let text = "Say \"héllo\" \\ now\r\n\tthen\n\\n $HOME\n"
        let block = TextBlock(fields: [.init(key: "content", value: text), .init(key: "title", value: "")])

        XCTAssertEqual(TextBlock.blocks(in: block.text)[0].fields.first?.value, text)
        XCTAssertTrue(block.text.hasSuffix("title=\n"))
    }

    func testARepeatedKeyGivesEachValue() {
        XCTAssertEqual(TextBlock.blocks(in: "point=1\ntitle=x\npoint=2")[0].values("point"), ["1", "2"])
    }

    func testANumberAndAFlagSkipABadValue() {
        let block = TextBlock.blocks(in: "a=0.5\nb=wide\nc=nan\nd=true\ne=maybe\nf=false")[0]

        XCTAssertEqual(block.number("a"), 0.5)
        XCTAssertNil(block.number("b"))
        XCTAssertNil(block.number("c"))
        XCTAssertEqual(block.flag("d"), true)
        XCTAssertNil(block.flag("e"))
        XCTAssertEqual(block.flag("f"), false)
    }

    func testAMetricReadsItsKeys() {
        let output = Frame(text: """
        frame=
        class=gap-inner

        text=m
        value=6 open
        color=warn

        box=list
        role=list

        item=Fix "tray"
        parent=list
        detail=failing
        color=bad

        item=Docs
        parent=list
        """)

        XCTAssertEqual(MetricValue(output: output), MetricValue(
            title: "6 open",
            tone: .warn,
            rows: [.init(title: "Fix \"tray\"", detail: "failing", tone: .bad), .init(title: "Docs")]
        ))
    }

    func testAMetricSkipsABadToneAndNeedsATitle() {
        XCTAssertNil(MetricValue(output: Frame(text: "text=m\ndetail=Only")))
        XCTAssertEqual(MetricValue(output: Frame(text: "text=m\nvalue=A\ncolor=purple\nfuture=key")), MetricValue(title: "A"))
    }

    func testAnItemNeedsAnIdAndTakesItAsItsTitleWhenItHasNone() {
        XCTAssertEqual(Frame(text: "item=").items, [])
        XCTAssertEqual(Frame(text: "item=😀").items.first?.title, "😀")
        XCTAssertEqual(
            Frame(text: "item=a\ntitle=A\ndetail=B\nicon=/f\nhides=x\nhides=y").items,
            [SpotItem(title: "A", subtitle: "B", run: "a", picture: .file("/f"), hides: ["x", "y"])]
        )
    }

    func testASeriesItemDrawsABarForEachPointUpToItsMaxWithAGapForADash() throws {
        let bars = try XCTUnwrap(Frame(text: "box=list\nrole=list\n\ntext=heading\nparent=list\nvalue=Used\n\nbox=used\nparent=list\n\nnumber=a\nvariant=series\nparent=used\nvalue=2\nvalue=-\nvalue=4").items.first)
        let capped = try XCTUnwrap(Frame(text: "number=a\nvariant=series\nvalue=2\nvalue=4\nmax=8").items.first)
        let check = try XCTUnwrap(Frame(text: "item=a\nchecked=true").items.first)

        XCTAssertEqual(bars.number?.scaledPoints, [0.5, nil, 1])
        XCTAssertEqual(bars.number?.text, "4")
        XCTAssertEqual(bars.section, "Used")
        XCTAssertFalse(bars.isOn)
        XCTAssertEqual(capped.number?.scaledPoints, [0.25, 0.5])
        XCTAssertNil(check.number)
        XCTAssertEqual(Frame(text: "number=a\nvariant=series\nvalue=nan\nvalue=2").items.first?.number?.scaledPoints, [nil, 1])
        XCTAssertTrue(check.isOn)
    }

    func testAListTitlesTheFirstRowOfEachSectionUntilASearch() {
        let items = ["a Used", "b Used", "c Failing", "d"].map { word in
            let parts = word.split(separator: " ").map(String.init)
            return SpotItem(title: parts[0], run: parts[0], section: parts.count > 1 ? parts[1] : nil)
        }
        var list = ItemList(items: items)

        XCTAssertEqual(list.sectionStarts, ["a": "Used", "c": "Failing"])
        XCTAssertEqual(list.lineCount, list.shown.count + 2)
        XCTAssertEqual(list.run(at: 0), "a")
        XCTAssertNil(list.run(at: list.shown.count))
        _ = list.search("b")
        XCTAssertEqual(list.sectionStarts, [:])
        XCTAssertEqual(list.lineCount, list.shown.count)
    }

    func testAnItemShowsItsPathAsItsSpotThenItsPlace() {
        let spot = Spot(id: "s", name: "System Settings", url: URL(fileURLWithPath: "/settings.sh"))
        let volume = SpotItem(title: "Volume", subtitle: "Loud", run: "v", place: "Sound")

        XCTAssertEqual(volume.path(in: spot), "System Settings › Sound")
        XCTAssertEqual(SpotItem(title: "Sound", subtitle: "Loud", run: "s").path(in: spot), "System Settings")
    }

    func testAWordIsAFieldOnlyWithAKnownKeyAndKeepsEachLaterEqualsSign() {
        XCTAssertEqual(TextBlock.Field(word: "url=https://a.b/?q=1", keys: ["url"]), TextBlock.Field(key: "url", value: "https://a.b/?q=1"))
        XCTAssertEqual(TextBlock.Field(word: "url=", keys: ["url"]), TextBlock.Field(key: "url", value: ""))
        XCTAssertNil(TextBlock.Field(word: "link=a", keys: ["url"]))
        XCTAssertNil(TextBlock.Field(word: "url", keys: ["url"]))
    }
}
