@testable import OpenspotCore
import XCTest

final class NumberReadingTests: XCTestCase {
    private func part(_ text: String) throws -> SpotPart {
        try XCTUnwrap(Frame(text: text.placed).parts.first)
    }

    func testANumberWritesItsUnitAfterItsValueAndFillsToItsMax() throws {
        let battery = try part("number=battery\ntitle=Battery\nvalue=84\nmax=100\nunit=%\ndetail=3:12 left\n")

        XCTAssertEqual(battery.number?.text, "84%")
        XCTAssertEqual(battery.number?.fill, 0.84)
        XCTAssertEqual(battery.title, "Battery")
        XCTAssertEqual(battery.detail, "3:12 left")
    }

    func testAUnitThatTheShownTextHoldsIsNotWrittenTwice() throws {
        XCTAssertEqual(try part("number=price\nvalue=13.46\ndisplay=$13.46\nunit=$\n").number?.text, "$13.46")
        XCTAssertEqual(try part("number=weight\nvalue=12\nunit=kg\n").number?.text, "12 kg")
        XCTAssertEqual(try part("number=at\nvalue=14:30\n").number?.text, "14:30")
    }

    func testANumberWithNoMaxHasNoFill() throws {
        XCTAssertNil(try part("number=cups\nvalue=3\n").number?.fill)
    }

    func testASeriesHoldsItsPointsOnOneLineAndShowsItsLast() throws {
        let cpu = try XCTUnwrap(try part("number=cpu\nvariant=series\nmax=100\nunit=%\nvalue=12\nvalue=18\nvalue=25\n").number)

        XCTAssertEqual(cpu.points, [12, 18, 25])
        XCTAssertTrue(cpu.isSeries)
        XCTAssertEqual(cpu.text, "25%")
        XCTAssertNil(cpu.fill)
        XCTAssertEqual(cpu.scaledPoints, [0.12, 0.18, 0.25])
        XCTAssertEqual(cpu.look, .stat)
    }

    func testADashInASeriesIsAGap() throws {
        XCTAssertEqual(try part("number=cpu\nvariant=series\nvalue=2\nvalue=-\nvalue=4\n").number?.scaledPoints, [0.5, nil, 1])
    }

    func testAGraphIsNoKind() {
        XCTAssertTrue(Frame(text: "graph=disk\nvalue=0.5\n".placed).parts.isEmpty)
    }

    func testANumberRowSendsNoKeyOfTheBlockAsItsOwn() {
        let plain = Frame(text: "number=a\nvalue=1\nmax=5\nunit=%\ndisplay=1 of 5\n").items.first
        let own = Frame(text: "number=a\nvalue=1\nmax=5\nselectable=true\ndata.meeting=42\n").items.first

        XCTAssertEqual(plain?.fields, [])
        XCTAssertEqual(own?.fields.first { $0.key == "data.meeting" }?.value, "42")
    }

    func testANumberIsPlainTextUnlessItsTypeAsksForARingOrABar() throws {
        XCTAssertEqual(try part("number=battery\nvalue=84\nmax=100\n").number?.look, .stat)
        XCTAssertEqual(try part("number=battery\nvalue=84\nmax=100\nvariant=ring\n").number?.look, .ring)
        XCTAssertEqual(try part("number=battery\nvalue=84\nmax=100\nvariant=bar\n").number?.look, .bar)
    }

    func testANumberOfSeveralValuesSharesItsRingByTheirSumAndShowsTheSum() throws {
        let block = try part("number=junk\nvalue=6\nvalue=3\nvalue=1\nunit=GB\nvariant=ring\ncolor=accent\ncolor=warn\ncolor=#8e8e93\n")
        let caches = try XCTUnwrap(block.number)

        XCTAssertEqual(caches.parts.map(\.share), [0.6, 0.3, 0.1])
        XCTAssertEqual(caches.parts.map(\.color), [.accent, .warn, PartColor(text: "#8e8e93")])
        XCTAssertEqual(caches.text, "10 GB")
        XCTAssertEqual(caches.look, .ring)
    }

    func testThePartBlocksAfterANumberAreItsPartsWithTheirNamesAndColours() throws {
        let junk = try XCTUnwrap(try part("number=junk\nvariant=list\nunit=GB\n\nnumber=xcode\nparent=junk\ntitle=Xcode builds\nvalue=6\ncolor=accent\n\nnumber=npm\nparent=junk\ntitle=npm cache\nvalue=3\ndisplay=3.0 GB\n\nnumber=pip\nparent=junk\nvalue=1\n\ntext=after\nvalue=After\n").number)

        XCTAssertEqual(junk.look, .list)
        XCTAssertEqual(junk.parts.map(\.title), ["Xcode builds", "npm cache", "pip"])
        XCTAssertEqual(junk.parts.map(\.text), ["6 GB", "3.0 GB", "1 GB"])
        XCTAssertEqual(junk.parts.map(\.color), [.accent, .accent, .accent])
        XCTAssertEqual(junk.parts.map(\.share), [0.6, 0.3, 0.1])
        XCTAssertEqual(junk.text, "10 GB")
        XCTAssertEqual(Frame(text: "number=junk\nvariant=ring\n\nnumber=a\nparent=junk\nvalue=1\n\nnumber=b\nparent=junk\nvalue=2\n\ntext=after\nvalue=After\n".placed).parts.map(\.id), ["junk", "after"])
    }

    func testAPartWithAnUnknownKeyOrColourIsAFaultAndPartsNeedNoMax() throws {
        func faults(_ text: String) -> [String] { FrameCheck(text: text.placed).partFaults }

        XCTAssertEqual(faults("number=n\nvariant=ring\n\nnumber=a\nparent=n\nvalue=1\n\nnumber=b\nparent=n\nvalue=2\n"), [])
        XCTAssertEqual(faults("number=n\nvariant=ring\n\nnumber=a\nparent=n\nvalue=1\nicon=x\n\nnumber=b\nparent=n\nvalue=2\ncolor=pink\n"), [
            "the number a of n has an unknown key: icon",
            "the part n needs a color as #rrggbb or accent, good, warn or bad: pink",
        ])
    }

    func testEachPartStartsWhereTheLastEndsAndAPartWithNoColourIsAShadeOfTheAccent() throws {
        let caches = try XCTUnwrap(try part("number=junk\nvariant=ring\nvalue=5\nvalue=3\nvalue=2\ncolor=warn\n").number)
        let battery = try XCTUnwrap(try part("number=battery\nvariant=ring\nvalue=84\nmax=100\n").number)

        XCTAssertEqual(caches.parts.map(\.from), [0, 0.5, 0.8])
        XCTAssertEqual(caches.parts.map(\.color), [.warn, .accent, .accent])
        XCTAssertEqual(caches.parts.map(\.strength), [1, 0.68, 0.45])
        XCTAssertEqual(battery.parts.map(\.color), [nil])
        XCTAssertEqual(battery.parts.map(\.strength), [1])
    }

    func testAnEmptyDisplayShowsNoWords() throws {
        XCTAssertEqual(try part("number=disk\nvalue=20\nvalue=30\nmax=100\nvariant=bar\ndisplay=\n").number?.text, "")
    }

    func testSeveralValuesUnderAMaxFillOnlyTheirShareAndStopAtTheEnd() throws {
        XCTAssertEqual(try part("number=disk\nvalue=20\nvalue=30\nmax=100\nvariant=bar\n").number?.parts.map(\.share), [0.2, 0.3])
        XCTAssertEqual(try part("number=disk\nvalue=80\nvalue=30\nmax=100\nvariant=bar\n").number?.parts.map(\.share).map { ($0 * 100).rounded() }, [80, 20])
    }

    func testOneValueKeepsOneShareAndColour() throws {
        let block = try part("number=battery\nvalue=84\nmax=100\nvariant=ring\ncolor=good\n")
        let battery = try XCTUnwrap(block.number)

        XCTAssertEqual(battery.parts.map(\.share), [0.84])
        XCTAssertEqual(battery.parts.map(\.color), [.good])
        XCTAssertEqual(try part("number=cups\nvalue=3\n").number?.parts.map(\.share), [0])
    }

    func testAColourIsANameOfTheThemeOrAHexAndAnyOtherIsAFault() throws {
        func faults(_ text: String) throws -> [String] { BlockKind.faults(in: try XCTUnwrap(TextBlock.blocks(in: text).first)) }

        XCTAssertEqual(try faults("number=n\nvalue=1\nvalue=2\nvariant=ring\ncolor=accent\ncolor=#ff9f0a\n"), [])
        XCTAssertEqual(try faults("text=t\ncolor=good\n"), [])
        XCTAssertEqual(try faults("number=n\nvalue=1\nvalue=2\nvariant=ring\ncolor=accent\ncolor=pink\n"), ["the part n needs a color as #rrggbb or accent, good, warn or bad: pink"])
    }

    func testARingOrABarWithNoMaxAndAnUnknownTypeAreFaults() throws {
        func faults(_ text: String) throws -> [String] { BlockKind.faults(in: try XCTUnwrap(TextBlock.blocks(in: text).first)) }

        XCTAssertEqual(try faults("number=n\nvalue=1\nvariant=ring\n"), ["the number n has variant=ring, which needs a max"])
        XCTAssertEqual(try faults("number=n\nvalue=1\nmax=2\nvariant=bar\n"), [])
        XCTAssertEqual(try faults("number=n\nvalue=1\nvariant=pie\n"), ["the number n has an unknown variant: pie. Use ring, bar, list or series"])
    }

    func testAListRepeatsItsKeyAndACommaInsideAValueStaysOneValue() throws {
        func faults(_ text: String) throws -> [String] { BlockKind.faults(in: try XCTUnwrap(TextBlock.blocks(in: text).first)) }

        XCTAssertEqual(try faults("number=n\nvalue=1\nvalue=2\n"), [])
        XCTAssertEqual(try faults("number=s\nvariant=series\nvalue=1\nvalue=2\n"), [])
        XCTAssertEqual(try part("number=s\nvariant=series\nvalue=1,2\n").number?.points, [nil])
        XCTAssertEqual(try faults("number=n\nvalue=1\nvalue=2\ncolor=accent,warn\n"), ["the part n needs a color as #rrggbb or accent, good, warn or bad: accent,warn"])
    }

    func testAChartAndALookAreUnknownKeys() throws {
        let chart = try XCTUnwrap(TextBlock.blocks(in: "number=n\nvalue=1\nmax=2\nchart=ring\n").first)
        let look = try XCTUnwrap(TextBlock.blocks(in: "number=battery\nvalue=84\nmax=100\nlook=bar\n").first)

        XCTAssertEqual(BlockKind.faults(in: chart), ["the part n has an unknown key: chart"])
        XCTAssertEqual(BlockKind.faults(in: look), ["the part battery has an unknown key: look"])
        XCTAssertEqual(try part("number=battery\nvalue=84\nmax=100\nlook=bar\n").number?.look, .stat)
    }

    func testAddAppendsPointsAfterTheValueAndKeepDropsTheOldest() throws {
        XCTAssertEqual(try part("number=s\nvariant=series\nvalue=1\nvalue=2\nadd=3\nadd=4\nkeep=3\n").number?.points, [2, 3, 4])
        XCTAssertEqual(try part("number=s\nvariant=series\nadd=5\n").number?.points, [5])
    }

    func testASeriesKeepsSixtyPointsByDefaultAndSixHundredAtMost() throws {
        let many = (1...700).map(String.init).joined(separator: "\nvalue=")

        XCTAssertEqual(try part("number=s\nvariant=series\nvalue=\(many)\n").number?.points.count, 60)
        XCTAssertEqual(try part("number=s\nvariant=series\nvalue=\(many)\nkeep=1000\n").number?.points.count, 600)
        XCTAssertEqual(try part("number=s\nvariant=series\nvalue=\(many)\nkeep=1000\n").number?.points.last, 700)
    }

    func testALaterBlockAddsPointsAndAValueReplacesThemFirst() throws {
        let added = try part("number=s\nvariant=series\nvalue=1\nvalue=2\n\nnumber=s\nvariant=series\nadd=3\n\nnumber=s\nvariant=series\nadd=4\nadd=5\nkeep=4\n")
        let replaced = try part("number=s\nvariant=series\nvalue=1\nvalue=2\nadd=3\n\nnumber=s\nvariant=series\nvalue=9\nadd=10\n")
        let kept = try part("number=s\nvariant=series\nvalue=1\nvalue=2\nadd=3\n\nnumber=s\nvariant=series\ntitle=T\n")

        XCTAssertEqual(added.number?.points, [2, 3, 4, 5])
        XCTAssertEqual(replaced.number?.points, [9, 10])
        XCTAssertEqual(kept.number?.points, [1, 2, 3])
    }

    func testANumberPrintedAsARowShowsItsValueOrItsRingOnTheRight() throws {
        let frame = Frame(text: "frame=\nclass=gap-inner\n\nnumber=cpu\nvalue=10\nmax=100\n\nbox=list\nrole=list\n\nnumber=cpu-1\nparent=list\ntitle=WindowServer\nvalue=32.7\nunit=%\n\nnumber=device-1\nparent=list\ntitle=AirPods\nvalue=74\nmax=100\nunit=%\nvariant=ring\n")

        XCTAssertEqual(frame.items.map(\.run), ["cpu-1", "device-1"])
        XCTAssertEqual(frame.items.first?.number?.text, "32.7%")
        XCTAssertNil(frame.items.first?.number?.fill)
        XCTAssertEqual(frame.items.last?.number?.fill, 0.74)
        XCTAssertEqual(frame.items.last?.number?.bare, "74")
        XCTAssertEqual(frame.items.map { $0.number?.look }, [.stat, .ring])
    }

    func testARingOrABarIsAGaugeInTheMenuBarAndAPlainNumberIsItsText() throws {
        let value = try XCTUnwrap(MetricValue(output: Frame(text: "number=battery\ntitle=Battery\nvalue=84\nmax=100\nunit=%\nvariant=ring\n")))
        let bar = try XCTUnwrap(MetricValue(output: Frame(text: "number=battery\ntitle=Battery\nvalue=84\nmax=100\nunit=%\nvariant=bar\n")))
        let plain = try XCTUnwrap(MetricValue(output: Frame(text: "number=battery\ntitle=Battery\nvalue=84\nmax=100\nunit=%\n")))

        XCTAssertEqual(bar.kind, .gauge)
        XCTAssertEqual(plain.kind, .value)

        XCTAssertEqual(value.kind, .gauge)
        XCTAssertEqual(value.title, "84%")
        XCTAssertEqual(value.number?.fill, 0.84)
    }

    func testASeriesIsATrendInTheMenuBar() throws {
        let value = try XCTUnwrap(MetricValue(output: Frame(text: "number=cpu\nvariant=series\nmax=100\nunit=%\nvalue=12\nvalue=25\n")))

        XCTAssertEqual(value.kind, .trend)
        XCTAssertEqual(value.title, "25%")
        XCTAssertEqual(value.number?.scaledPoints, [0.12, 0.25])
    }
}
