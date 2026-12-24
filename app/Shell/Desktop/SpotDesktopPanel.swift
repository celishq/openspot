import AppKit
import OpenspotCore

final class SpotDesktopPanel: NSPanel {
    static func make(model: SpotsModel, card: DesktopCard, frame: CGRect) -> SpotDesktopPanel {
        let panel = SpotDesktopPanel(contentRect: frame, styleMask: [.borderless, .nonactivatingPanel, .fullSizeContentView], backing: .buffered, defer: false)
        panel.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        panel.canHide = false
        panel.take(clear: SpotDesktopCardView(model: model, id: card.id), level: NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopIconWindow)) + 1))
        panel.take(SurfaceEdge(card: card.size))
        return panel
    }

    func move(to frame: CGRect, size: SpotSize) {
        if frame != self.frame { setFrame(frame, display: true) }
        take(SurfaceEdge(card: size))
    }
}
