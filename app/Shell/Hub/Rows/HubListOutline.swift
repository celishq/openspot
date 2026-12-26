import AppKit
import OpenspotCore
import SwiftUI

struct HubListOutline: NSViewRepresentable {
    let hub: HubBook
    let isQuiet: Bool

    func makeNSView(context: Context) -> OutlineRows {
        OutlineRows(hub: hub)
    }

    func updateNSView(_ view: OutlineRows, context: Context) {
        view.isQuiet = isQuiet
        view.highlight()
    }

    final class OutlineRows: NSView {
        private let hub: HubBook
        private weak var found: NSOutlineView?
        var isQuiet = false

        init(hub: HubBook) {
            self.hub = hub
            super.init(frame: .zero)
        }

        @available(*, unavailable)
        required init?(coder: NSCoder) {
            nil
        }

        override func hitTest(_ point: NSPoint) -> NSView? {
            nil
        }

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            found = nil
            guard window != nil else { return }
            hub.keep(listRows: HubListRows(
                count: { [weak self] in self?.outline?.numberOfRows ?? 0 },
                index: { [weak self] point in self?.index(at: point) },
                frame: { [weak self] index in self?.frame(of: index) }
            ))
        }

        private var outline: NSOutlineView? {
            if let found, found.window === window { return found }
            let center = convert(CGPoint(x: bounds.midX, y: bounds.midY), to: nil)
            var place = superview
            while let here = place {
                if let match = Self.outlines(in: here).first(where: { $0.enclosingScrollView.map { $0.convert($0.bounds, to: nil).contains(center) } ?? false }) {
                    found = match
                    return match
                }
                place = here.superview
            }
            return nil
        }

        func highlight() {
            let style: NSTableView.SelectionHighlightStyle = isQuiet ? .none : .regular
            guard let outline, outline.selectionHighlightStyle != style else { return }
            outline.selectionHighlightStyle = style
        }

        override func layout() {
            super.layout()
            highlight()
        }

        private func index(at point: CGPoint) -> Int? {
            guard let outline, let content = window?.contentView else { return nil }
            let local = outline.convert(content.isFlipped ? point : CGPoint(x: point.x, y: content.bounds.height - point.y), from: content)
            let row = outline.row(at: local)
            return row < 0 ? nil : row
        }

        private func frame(of index: Int) -> CGRect? {
            guard let outline, let content = window?.contentView, index < outline.numberOfRows else { return nil }
            let row = outline.rect(ofRow: index)
            guard row.intersects(outline.visibleRect) else { return nil }
            let rect = outline.convert(row, to: content)
            return content.isFlipped ? rect : CGRect(x: rect.minX, y: content.bounds.height - rect.maxY, width: rect.width, height: rect.height)
        }

        private static func outlines(in view: NSView) -> [NSOutlineView] {
            view.subviews.flatMap { ($0 as? NSOutlineView).map { [$0] } ?? outlines(in: $0) }
        }
    }
}
