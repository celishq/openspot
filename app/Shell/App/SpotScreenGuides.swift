import AppKit
import Observation
import OpenspotCore
import SwiftUI

final class SpotScreenGuides: NSPanel {
    private let look = ScreenGuidesLook()

    override var canBecomeKey: Bool { false }
    override var canBecomeMain: Bool { false }

    static func make() -> SpotScreenGuides {
        let window = SpotScreenGuides(contentRect: NSScreen.main?.visibleFrame ?? .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.level = .floating
        window.ignoresMouseEvents = true
        window.hidesOnDeactivate = false
        window.isReleasedWhenClosed = false
        let hosting = NSHostingView(rootView: ScreenGuidesView(look: window.look))
        hosting.sizingOptions = []
        window.contentView = hosting
        hosting.layoutSubtreeIfNeeded()
        return window
    }

    func show(_ guides: PanelDrag.Guides?, below panel: NSWindow) {
        guard let guides else { return hide() }
        if guides.area != frame { setFrame(guides.area, display: false) }
        if !look.isShown {
            order(.below, relativeTo: panel.windowNumber)
            look.isShown = true
        }
        if look.ridesVertical != guides.ridesVertical { look.ridesVertical = guides.ridesVertical }
        if look.ridesHorizontal != guides.ridesHorizontal { look.ridesHorizontal = guides.ridesHorizontal }
    }

    func hide() {
        guard look.isShown else { return }
        look.isShown = false
        DispatchQueue.main.asyncAfter(deadline: .now() + MotionTokens.fadeOut) { [weak self] in
            guard let self, !self.look.isShown else { return }
            self.orderOut(nil)
        }
    }
}

@MainActor @Observable private final class ScreenGuidesLook {
    var isShown = false
    var ridesVertical = false
    var ridesHorizontal = false

    nonisolated deinit {}
}

private struct ScreenGuidesView: View {
    let look: ScreenGuidesLook

    var body: some View {
        ZStack {
            ScreenGuideLine(isVertical: true, isRidden: look.ridesVertical)
            ScreenGuideLine(isVertical: false, isRidden: look.ridesHorizontal)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .modifier(SpotShownFade(isShown: look.isShown))
        .allowsHitTesting(false)
        .id(SpotLoadedTheme.shared.layout)
    }
}

private struct ScreenGuideLine: View {
    let isVertical: Bool
    let isRidden: Bool

    var body: some View {
        ZStack {
            line(SpotTheme.guide, SpotTokens.panelGuideLine)
                .shadow(color: SpotTheme.guideEdge, radius: SpotTokens.panelGuideShadow)
            line(SpotTheme.accent, SpotTokens.panelGuideRiddenLine)
                .modifier(SpotShownFade(isShown: isRidden))
        }
    }

    private func line(_ colour: some View, _ width: CGFloat) -> some View {
        colour.frame(width: isVertical ? width : nil, height: isVertical ? nil : width)
    }
}
