import AppKit
import OpenspotCore
import SwiftUI

final class SpotFloatOutline: NSPanel {
    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    static func make(size: CGSize, edge: SurfaceEdge) -> SpotFloatOutline {
        let window = SpotFloatOutline(contentRect: NSRect(origin: .zero, size: size), styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.level = .floating
        window.ignoresMouseEvents = true
        window.hidesOnDeactivate = false
        window.isReleasedWhenClosed = false
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        let hosting = NSHostingView(rootView: SpotRoundShape(edge).strokeBorder(SpotTheme.accent.color, style: StrokeStyle(lineWidth: SpotTokens.ring, dash: [SpotTokens.windowGuideDash, SpotTokens.windowGuideDashGap])))
        hosting.sizingOptions = []
        window.contentView = hosting
        return window
    }

    func show(under pointer: NSPoint) {
        guard let origin = ScreenPlace(screens: ScreenPlace.Screen.all).origin(of: frame.size, under: pointer) else { return }
        setFrameOrigin(origin)
        orderFrontRegardless()
    }
}
