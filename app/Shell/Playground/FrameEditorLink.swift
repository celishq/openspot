import AppKit
import OpenspotCore

@MainActor
final class FrameEditorLink: NSObject, NSTextViewDelegate {
    var onEdit: (String) -> Void

    init(onEdit: @escaping (String) -> Void) {
        self.onEdit = onEdit
    }

    func textDidChange(_ notification: Notification) {
        guard let view = notification.object as? NSTextView else { return }
        Self.colour(view)
        view.enclosingScrollView?.verticalRulerView?.needsDisplay = true
        onEdit(view.string)
    }

    static func colour(_ view: NSTextView) {
        guard let storage = view.textStorage else { return }
        let whole = NSRange(location: 0, length: storage.length)
        storage.beginEditing()
        storage.setAttributes([.font: SpotType.codeText, .foregroundColor: NSColor.labelColor], range: whole)
        for line in FrameSyntax.lines(in: storage.string) {
            if line.role == .end { storage.addAttribute(.foregroundColor, value: NSColor.tertiaryLabelColor, range: line.range) }
            guard let key = line.key, let value = line.value else { continue }
            storage.addAttribute(.foregroundColor, value: NSColor.secondaryLabelColor, range: key)
            storage.addAttribute(.foregroundColor, value: NSColor.tertiaryLabelColor, range: NSRange(location: value.location - 1, length: 1))
            if line.role == .head {
                storage.addAttribute(.font, value: SpotType.codeHead, range: NSRange(location: key.location, length: key.length + 1 + value.length))
                storage.addAttribute(.foregroundColor, value: NSColor.labelColor, range: key)
            }
        }
        storage.endEditing()
        view.typingAttributes = [.font: SpotType.codeText, .foregroundColor: NSColor.labelColor]
    }
}
