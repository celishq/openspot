import AppKit
import OpenspotCore

extension NSTextView {
    func takesCaretRoom(_ takes: Bool) {
        let room = takes ? SpotTokens.fieldCaretRoom : 0
        guard isFieldEditor, textContainerInset.width != room else { return }
        textContainerInset.width = room
    }

    func keepsOneLine(_ isOne: Bool) {
        takesCaretRoom(isOne)
        guard isFieldEditor, isHorizontallyResizable != isOne, let container = textContainer, let field = delegate as? NSTextField else { return }
        field.cell?.wraps = !isOne
        field.cell?.isScrollable = isOne
        let width = isOne ? CGFloat.greatestFiniteMagnitude : field.bounds.width
        container.widthTracksTextView = false
        isHorizontallyResizable = isOne
        maxSize.width = width
        container.size.width = width
        if !isOne { setFrameSize(NSSize(width: width, height: frame.height)) }
        sizeToFit()
        scrollRangeToVisible(selectedRange())
    }
}
