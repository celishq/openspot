import AppKit

/// The field over a figure where a person types its words. It copies and pastes through the clipboard of Draw, since the
/// sandbox keeps the clipboard of AppKit from a spot.
final class Words: NSTextView {
    private var clipboard = Clipboard()

    convenience init(clipboard: Clipboard) {
        self.init(frame: .zero)
        self.clipboard = clipboard
    }

    override func copy(_ sender: Any?) {
        copySelection()
    }

    override func cut(_ sender: Any?) {
        if copySelection() { insertText("", replacementRange: selectedRange()) }
    }

    override func paste(_ sender: Any?) {
        if case .text(let text) = clipboard.read() { insertText(text, replacementRange: selectedRange()) }
    }

    @discardableResult
    private func copySelection() -> Bool {
        let range = selectedRange()
        guard range.length > 0 else { return false }
        return (try? clipboard.copy((string as NSString).substring(with: range))) != nil
    }
}
