import AppKit
import XCTest

@MainActor
final class FieldLineTests: XCTestCase {
    private let link = "https://shop.example/" + String(repeating: "a-long-part/", count: 20) + "END"

    private func editor() throws -> NSTextView {
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 200, height: 30), styleMask: .borderless, backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        addTeardownBlock { @MainActor in window.close() }
        let field = NSTextField(wrappingLabelWithString: link)
        field.isEditable = true
        field.frame = NSRect(x: 0, y: 0, width: 200, height: 20)
        window.contentView?.addSubview(field)
        window.makeFirstResponder(field)
        let text = try XCTUnwrap(window.firstResponder as? NSTextView)
        text.textContainer?.widthTracksTextView = false
        text.isHorizontallyResizable = false
        return text
    }

    private func isCaretInSight(_ text: NSTextView) throws -> Bool {
        let window = try XCTUnwrap(text.window)
        let caret = window.convertFromScreen(text.firstRect(forCharacterRange: text.selectedRange(), actualRange: nil))
        let clip = try XCTUnwrap(text.superview)
        let shown = clip.convert(clip.bounds, to: nil)
        return caret.midX >= shown.minX - 1 && caret.midX <= shown.maxX + 1 && caret.midY >= shown.minY && caret.midY <= shown.maxY
    }

    func testTheEndsOfTheLineAreTheEndsOfALinkLongerThanTheField() throws {
        let text = try editor()
        text.keepsOneLine(true)

        text.moveToRightEndOfLine(nil)
        XCTAssertEqual(text.selectedRange().location, link.utf16.count)
        XCTAssertTrue(try isCaretInSight(text))

        text.moveToLeftEndOfLine(nil)
        XCTAssertEqual(text.selectedRange().location, 0)
        XCTAssertTrue(try isCaretInSight(text))
    }

    func testEachStepOfTheCaretStaysInSight() throws {
        let text = try editor()
        text.keepsOneLine(true)
        text.setSelectedRange(NSRange(location: 0, length: 0))

        for place in 1...link.utf16.count {
            text.moveRight(nil)
            XCTAssertEqual(text.selectedRange().location, place)
            XCTAssertTrue(try isCaretInSight(text), "at \(place)")
        }
    }

    func testAFieldThatLeavesOneLineBreaksItsTextAgain() throws {
        let text = try editor()
        text.keepsOneLine(true)
        text.keepsOneLine(false)

        text.setSelectedRange(NSRange(location: 0, length: 0))
        text.moveToRightEndOfLine(nil)
        XCTAssertLessThan(text.selectedRange().location, link.utf16.count)
    }

    func testAFocusedFieldKeepsItsTextWhereItWasOnOneLineAndOnMore() throws {
        let text = try editor()
        let start = NSRange(location: 0, length: 0)
        text.setSelectedRange(start)
        let place = text.firstRect(forCharacterRange: start, actualRange: nil).minX

        text.keepsOneLine(true)
        XCTAssertEqual(text.firstRect(forCharacterRange: start, actualRange: nil).minX, place)

        text.keepsOneLine(false)
        XCTAssertEqual(text.firstRect(forCharacterRange: start, actualRange: nil).minX, place)
    }
}
