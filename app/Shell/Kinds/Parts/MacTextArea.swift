import AppKit
import OpenspotCore
import SwiftUI

struct MacTextArea: NSViewRepresentable {
    enum Source {
        case value(String, (String) -> Void)
        case file(TextFile?, isReadOnly: Bool)
    }

    let source: Source
    let caretLine: Int?

    func makeCoordinator() -> MacTextLink {
        MacTextLink()
    }

    func makeNSView(context: Context) -> NSScrollView {
        let scroll = NSTextView.scrollableTextView()
        scroll.drawsBackground = false
        scroll.automaticallyAdjustsContentInsets = false
        guard let view = scroll.documentView as? NSTextView else { return scroll }
        view.isRichText = false
        view.importsGraphics = false
        view.allowsUndo = true
        view.drawsBackground = false
        view.textContainerInset = .zero
        view.font = SpotType.bodyMeasure
        view.textColor = NSColor(SpotTheme.ink.color)
        view.delegate = context.coordinator
        view.textStorage?.delegate = context.coordinator
        context.coordinator.view = view
        context.coordinator.take(source, caretLine: caretLine)
        return scroll
    }

    func updateNSView(_ scroll: NSScrollView, context: Context) {
        context.coordinator.take(source, caretLine: caretLine)
    }

    static func dismantleNSView(_ scroll: NSScrollView, coordinator: MacTextLink) {
        coordinator.leave()
    }
}
