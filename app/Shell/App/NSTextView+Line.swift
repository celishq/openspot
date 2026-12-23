import AppKit
import OpenspotCore

extension NSTextView {
    func keepsOneLine(_ isOne: Bool) {
        guard isFieldEditor, isHorizontallyResizable != isOne, let container = textContainer, let field = delegate as? NSTextField else { return }
        field.cell?.wraps = !isOne
        field.cell?.isScrollable = isOne
        let width = isOne ? CGFloat.greatestFiniteMagnitude : field.bounds.width
        container.widthTracksTextView = false
        textContainerInset.width = isOne ? SpotTokens.fieldCaretRoom : 0
        isHorizontallyResizable = isOne
        maxSize.width = width
        container.size.width = width
        if !isOne { setFrameSize(NSSize(width: width, height: frame.height)) }
        sizeToFit()
        scrollRangeToVisible(selectedRange())
    }
}
