import XCTest

final class DrawWordTests: XCTestCase {
    func testACallIsAWordWithItsNumberItsArgumentsAndTheFirstValueOfEachKey() {
        let call = Call(id: "7", token: "t", arguments: ["rename"], input: [#"input.openspot.item=2:Work/pl\\an"#, #"input.name=Two\nlines"#, "input.name=Later"])

        XCTAssertEqual(Word(call), .ask(id: 7, arguments: ["rename"], input: ["input.openspot.item": #"2:Work/pl\an"#, "input.name": "Two\nlines"]))
    }

    func testAWrittenValueReadsBackTheSame() {
        for text in ["plain", "two\nlines", #"back\slash"#, #"\n as two signs"#, "ends with \\"] {
            XCTAssertEqual(Word.text(Word.written(text)), text)
        }
    }
}
