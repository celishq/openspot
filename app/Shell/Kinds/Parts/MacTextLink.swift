import AppKit
import OpenspotCore

@MainActor
final class MacTextLink: NSObject, NSTextViewDelegate, @preconcurrency NSTextStorageDelegate, TextSurface {
    weak var view: NSTextView?
    private var file: TextFile?
    private var onSet: ((String) -> Void)?
    private var known: String?
    private var caretLine: Int?
    private var isTaking = false

    var text: NSString {
        view?.textStorage?.mutableString ?? ""
    }

    func take(_ source: MacTextArea.Source, caretLine: Int?) {
        let isMoved = caretLine != self.caretLine
        self.caretLine = caretLine
        switch source {
        case .value(let text, let onSet):
            self.onSet = onSet
            guard text != known else { return }
            known = text
            show(text as NSString)
        case .file(let next, let isReadOnly):
            guard let next else { return }
            view?.isEditable = !isReadOnly && next.phase == .ready
            if next !== file {
                file?.detach(self)
                file = next
                next.attach(self)
            } else if isMoved, !next.isEdited {
                placeCaret()
            }
        }
    }

    func leave() {
        file?.detach(self)
        file = nil
    }

    func show(_ text: NSString) {
        guard let view, !text.isEqual(to: self.text as String) || text.length == 0 else { return placeCaret() }
        isTaking = true
        view.string = text as String
        isTaking = false
        view.undoManager?.removeAllActions(withTarget: view)
        placeCaret()
    }

    func apply(_ change: TextChange) {
        guard let view, let storage = view.textStorage else { return }
        if view.hasMarkedText() { view.unmarkText() }
        guard NSMaxRange(change.range) <= storage.length else { return }
        isTaking = true
        defer { isTaking = false }
        guard view.isEditable else { return storage.replaceCharacters(in: change.range, with: change.words) }
        let caret = view.selectedRange()
        guard view.shouldChangeText(in: change.range, replacementString: change.words) else { return }
        storage.replaceCharacters(in: change.range, with: change.words)
        view.didChangeText()
        view.setSelectedRange(change.moved(caret))
    }

    func textDidChange(_ notification: Notification) {
        guard !isTaking, let onSet, let view else { return }
        let text = view.string
        known = text
        onSet(text)
    }

    func textStorage(_ storage: NSTextStorage, didProcessEditing mask: NSTextStorageEditActions, range: NSRange, changeInLength delta: Int) {
        guard !isTaking, mask.contains(.editedCharacters), let file else { return }
        let old = NSRange(location: range.location, length: range.length - delta)
        file.edited(TextChange(range: old, words: storage.mutableString.substring(with: range)), in: self)
    }

    private func placeCaret() {
        guard let view else { return }
        let place = caretLine.map { SpotPart.end(ofLine: $0, in: text) } ?? text.length
        let range = NSRange(location: place, length: 0)
        view.setSelectedRange(range)
        view.scrollRangeToVisible(range)
    }
}
