import AppKit
import SwiftUI

extension NSPanel {
    func take(clear content: some View, hasShadow: Bool = false, level: NSWindow.Level = .floating) {
        isOpaque = false
        backgroundColor = .clear
        self.hasShadow = hasShadow
        self.level = level
        hidesOnDeactivate = false
        isReleasedWhenClosed = false
        let view = NSHostingView(rootView: content)
        view.sizingOptions = []
        contentView = view
    }
}
