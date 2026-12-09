import XCTest
@testable import OpenspotCore

final class SpotLinesTests: XCTestCase {
    private func fields(_ text: String) -> [[String]] {
        SpotLines(text).blocks.map { $0.fields.map { "\($0.key)=\($0.value)" } }
    }

    func testALineEndsAtALineFeedAndOneCarriageReturnBeforeItIsNoPartOfIt() {
        XCTAssertEqual(fields("item=a\r\ntitle=A\r\r\n\r\nitem=b\n"), [["item=a", "title=A\r"], ["item=b"]])
        XCTAssertEqual(SpotLines("item=a\r\ntitle=A\r\r\n").faults, [])
    }

    func testAByteOrderMarkAtTheStartIsNoPartOfTheText() {
        XCTAssertEqual(fields("\u{FEFF}item=a\ntitle=\u{FEFF}A\n"), [["item=a", "title=\u{FEFF}A"]])
    }

    func testOnlyAnEmptyLineEndsABlockAndAnyOtherLineWithoutAnEqualSignIsAFaultThatIsSkipped() {
        let lines = SpotLines("item=a\n  \ntitle=A\nnote\n\nitem=b\n")

        XCTAssertEqual(lines.blocks.map { $0.fields.map(\.key) }, [["item", "title"], ["item"]])
        XCTAssertEqual(lines.faults.map(\.line), [2, 4])
    }

    func testALineSplitsAtTheFirstEqualSignAndAnEmptyValueIsThere() {
        XCTAssertEqual(fields("item=a=b\ntitle=\n"), [["item=a=b", "title="]])
    }

    func testAValueHoldsOnlyTheThreeEscapesAndALineWithAnyOtherBackslashIsSkipped() {
        let lines = SpotLines("item=a\ntitle=one\\ntwo\\rthree\\\\four\ndetail=a\\tb\nicon=end\\\nkeywords=x\n")

        XCTAssertEqual(lines.blocks.map { $0.fields.map(\.value) }, [["a", "one\ntwo\rthree\\four", "x"]])
        XCTAssertEqual(lines.faults.map(\.line), [3, 4])
    }

    func testTheEncoderEscapesEachBackslashLineFeedAndCarriageReturnSoAValueComesBackWhole() {
        let value = "C:\\new\r\nline\\n"
        let text = TextBlock(fields: [.init(key: "item", value: "a"), .init(key: "title", value: value)]).text

        XCTAssertEqual(text, "item=a\ntitle=C:\\\\new\\r\\nline\\\\n\n")
        XCTAssertEqual(SpotLines(text).blocks.first?.value("title"), value)
    }

    func testCallAndEndCountOnAnyLineOfAFrameAndAreNoPartOfABlock() {
        let lines = SpotLines("frame=\ntitle=A\n\nitem=a\ncall=3\ntitle=B\n\nend=3\n")

        XCTAssertEqual(lines.call, "3")
        XCTAssertEqual(lines.end, "3")
        XCTAssertEqual(lines.blocks.map { $0.fields.map(\.key) }, [["frame", "title"], ["item", "title"]])
        XCTAssertEqual(lines.faults, [])
    }

    func testAnEndWithNoNumberIsTheEndOfCallZero() {
        XCTAssertEqual(SpotLines("end=\n").end, "0")
    }

    func testACallNumberWithALeadingZeroOrNoDigitsIsAFault() {
        for mark in ["end=07", "call=", "call=x", "end=-1", "end=1.0"] {
            let lines = SpotLines("\(mark)\nitem=a\n")
            XCTAssertNil(lines.call, mark)
            XCTAssertNil(lines.end, mark)
            XCTAssertEqual(lines.faults.map(\.line), [1], mark)
        }
        XCTAssertEqual(SpotLines("end=10\n").end, "10")
    }

    func testAFrameThatNamesTwoCallsSkipsTheLineThatNamesTheSecond() {
        let lines = SpotLines("call=1\nitem=a\nend=2\n")

        XCTAssertEqual(lines.call, "1")
        XCTAssertNil(lines.end)
        XCTAssertEqual(lines.faults.map(\.line), [3])
    }

    func testCallAndEndAreOrdinaryKeysOutsideAFrame() {
        let lines = SpotLines("call=7\narg=search\n", isFrame: false)

        XCTAssertEqual(lines.blocks.map { $0.fields.map(\.key) }, [["call", "arg"]])
        XCTAssertNil(lines.call)
    }

    func testABlockThatGivesAKnownIdAnotherKindIsAFaultThatIsSkipped() {
        let lines = SpotLines("frame=\n\ntext=a\nvalue=A\n\nitem=a\ntitle=B\n\ntext=a\nvalue=C\n")

        XCTAssertEqual(lines.blocks.map { $0.fields.map { "\($0.key)=\($0.value)" } }, [["frame="], ["text=a", "value=A"], ["text=a", "value=C"]])
        XCTAssertEqual(lines.faults.map(\.line), [6])
    }

    func testALaterFrameThatGivesAKnownIdAnotherKindIsSkippedAndAListKeyReplacesTheWholeList() {
        let first = FrameStream("frame=\n\nitem=a\ntitle=A\nkeywords=x\nkeywords=y\n", after: nil)
        let second = FrameStream("text=a\nvalue=B\n", after: first.drawn)
        let third = FrameStream("item=a\nkeywords=z\n", after: second.drawn)

        XCTAssertEqual(second.changed.map(\.firstLine), ["text=a"])
        XCTAssertEqual(SpotLines(third.text).blocks.map { $0.fields.map { "\($0.key)=\($0.value)" } }, [["frame="], ["item=a", "title=A", "keywords=z"]])
    }

    func testAFrameEndAloneOnALineEndsAFrameWithOrWithoutACarriageReturn() {
        var reader = SheetFrames()

        XCTAssertEqual(reader.read(Data("\u{FEFF}item=a\r\n---\r\nitem=b\n---\n".utf8)), ["item=a\r\n", "item=b\n"])
    }
}
