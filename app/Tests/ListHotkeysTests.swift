import XCTest
@testable import OpenspotCore

final class ListHotkeysTests: XCTestCase {
    private func text(hotkeys: String?, rows: [String]) -> String {
        let head = "box=list\nrole=list\n" + (hotkeys.map { "hotkeys=\($0)\n" } ?? "")
        return ([head] + rows.map { "item=\($0)\nparent=list\ntitle=\($0)\n" + ($0 == "empty" ? "hides=press\n" : "") }).joined(separator: "\n")
    }

    private func list(_ frame: Frame) -> ItemList {
        var list = ItemList(items: frame.items)
        list.take(hotkeys: frame.hotkeys)
        return list
    }

    func testAListTakesHotkeysOnlyWhenItSaysSo() {
        XCTAssertTrue(Frame(text: text(hotkeys: "true", rows: ["a"])).hotkeys)
        XCTAssertFalse(Frame(text: text(hotkeys: nil, rows: ["a"])).hotkeys)
    }

    func testAPlainListTakesHotkeysFromItsListBoxAndKeepsItsSearchAndActions() {
        let frame = Frame(text: "box=list\nrole=list\nhotkeys=true\n\nbutton=copy\ntitle=Copy\n\nitem=a\ntitle=A\n\nitem=b\ntitle=B\n")

        XCTAssertTrue(frame.hotkeys)
        XCTAssertEqual(list(frame).item(numbered: 2)?.run, "b")
        XCTAssertEqual(frame.search, .local)
        XCTAssertEqual(frame.actions.map(\.id), ["copy"])
        XCTAssertEqual(FrameCheck(text: "box=list\nrole=list\nhotkeys=true\n\nitem=a\ntitle=A\n").partFaults, [])
    }

    func testHotkeysOtherThanTrueIsReported() {
        XCTAssertEqual(FrameCheck(text: text(hotkeys: "yes", rows: ["a"])).partFaults, ["the list has hotkeys=yes, which takes only true"])
        XCTAssertEqual(FrameCheck(text: text(hotkeys: "true", rows: ["a"])).partFaults, [])
    }

    func testHotkeysOnTheRootAreAnUnknownKey() {
        XCTAssertEqual(FrameCheck(text: "frame=\nhotkeys=true\n\nitem=a\ntitle=A\n").partFaults, ["the root has an unknown key: hotkeys"])
    }

    func testAListWithHotkeysKeepsTheOrderItPrints() {
        XCTAssertFalse(Frame(text: text(hotkeys: "true", rows: ["a"])).keepsRecent)
        XCTAssertTrue(Frame(text: text(hotkeys: nil, rows: ["a"])).keepsRecent)
    }

    func testAnUnknownKeyOnAListIsReported() {
        XCTAssertEqual(FrameCheck(text: "box=list\nrole=list\nglow=1\n\nitem=a\nparent=list\ntitle=A\n").partFaults, ["the part list has an unknown key: glow"])
    }

    func testTheFirstNineRowsThatPressAreNumberedInTheirOrder() {
        let rows = ["empty"] + (1...10).map { "r\($0)" }
        let numbered = list(Frame(text: text(hotkeys: "true", rows: rows)))

        XCTAssertNil(numbered.number(of: "empty"))
        XCTAssertEqual((1...9).map { numbered.item(numbered: $0)?.run }, (1...9).map { "r\($0)" })
        XCTAssertNil(numbered.number(of: "r10"))
        XCTAssertNil(numbered.item(numbered: 10))
    }

    func testASearchNumbersTheRowsItShows() {
        var numbered = list(Frame(text: text(hotkeys: "true", rows: ["apple", "banana", "avocado"])))
        numbered.search("av")

        XCTAssertEqual(numbered.item(numbered: 1)?.run, "avocado")
        XCTAssertNil(numbered.item(numbered: 2))
    }

    func testAListWithoutHotkeysNumbersNoRow() {
        let plain = list(Frame(text: text(hotkeys: nil, rows: ["a", "b"])))

        XCTAssertNil(plain.number(of: "a"))
        XCTAssertNil(plain.item(numbered: 1))
    }
}
