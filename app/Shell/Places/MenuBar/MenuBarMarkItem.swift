import AppKit
import OpenspotCore
import SwiftUI

@MainActor
final class MenuBarMarkItem {
    let item: NSStatusItem
    private let host: MenuBarHost<MenuBarMarkItemView>
    private var mark: MenuBarMark?
    private var pulses = false

    init(item: NSStatusItem, mark: MenuBarMark, pulses: Bool) {
        self.item = item
        host = MenuBarHost(rootView: MenuBarMarkItemView(mark: mark, pulses: pulses))
        host.sizingOptions = [.intrinsicContentSize]
        host.autoresizingMask = [.width, .height]
        item.button?.addSubview(host)
        draw(mark, pulses: pulses)
    }

    func draw(_ mark: MenuBarMark, pulses: Bool) {
        guard self.mark != mark || self.pulses != pulses else { return }
        self.mark = mark
        self.pulses = pulses
        host.rootView = MenuBarMarkItemView(mark: mark, pulses: pulses) { [weak self] width in
            Task { @MainActor in self?.fit(width) }
        }
        fit(host.fittingSize.width)
        item.button?.toolTip = mark.summary
        item.button?.setAccessibilityLabel(mark.summary)
    }

    private func fit(_ natural: CGFloat) {
        let width = ceil(natural)
        if item.length != width { item.length = width }
        host.frame = NSRect(x: 0, y: 0, width: width, height: item.button?.bounds.height ?? 0)
    }
}
