import AppKit

final class LibrarySearchCell: NSSearchFieldCell {
    override init(textCell string: String) {
        super.init(textCell: string)
        isEditable = true
        isScrollable = true
        usesSingleLineMode = true
    }

    required init(coder: NSCoder) {
        super.init(coder: coder)
    }

    override func drawingRect(forBounds rect: NSRect) -> NSRect {
        searchTextRect(forBounds: rect)
    }

    override func edit(withFrame rect: NSRect, in controlView: NSView, editor: NSText, delegate: Any?, event: NSEvent?) {
        super.edit(withFrame: searchTextRect(forBounds: rect), in: controlView, editor: editor, delegate: delegate, event: event)
    }

    override func select(withFrame rect: NSRect, in controlView: NSView, editor: NSText, delegate: Any?, start: Int, length: Int) {
        super.select(withFrame: searchTextRect(forBounds: rect), in: controlView, editor: editor, delegate: delegate, start: start, length: length)
    }
}
