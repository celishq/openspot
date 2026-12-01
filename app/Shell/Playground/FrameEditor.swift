import AppKit
import OpenspotCore
import SwiftUI

struct FrameEditor: NSViewRepresentable {
    let text: String
    let faults: Set<Int>
    let onEdit: (String) -> Void

    func makeCoordinator() -> FrameEditorLink {
        FrameEditorLink(onEdit: onEdit)
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSTextView.scrollableTextView()
        scroll.drawsBackground = false
        guard let view = scroll.documentView as? NSTextView else { return scroll }
        view.font = SpotType.codeText
        view.isRichText = false
        view.allowsUndo = true
        view.isAutomaticQuoteSubstitutionEnabled = false
        view.isAutomaticDashSubstitutionEnabled = false
        view.isAutomaticTextReplacementEnabled = false
        view.isContinuousSpellCheckingEnabled = false
        view.drawsBackground = false
        view.textContainerInset = SpotTokens.playgroundEditorInset
        view.delegate = context.coordinator
        let gutter = FrameGutter(scrollView: scroll, orientation: .verticalRuler)
        gutter.faults = faults
        gutter.clientView = view
        scroll.verticalRulerView = gutter
        scroll.hasVerticalRuler = true
        scroll.rulersVisible = true
        view.string = text
        FrameEditorLink.colour(view)
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        context.coordinator.onEdit = onEdit
        if let gutter = scroll.verticalRulerView as? FrameGutter, gutter.faults != faults {
            gutter.faults = faults
            gutter.needsDisplay = true
        }
        guard let view = scroll.documentView as? NSTextView, view.string != text else { return }
        view.string = text
        FrameEditorLink.colour(view)
        scroll.verticalRulerView?.needsDisplay = true
    }
}
