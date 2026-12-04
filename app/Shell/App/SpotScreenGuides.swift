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

    func show(_ guides: WindowDrag.Guides?, below panel: NSWindow) {
        guard let guides else { return hide() }
        if guides.area != frame { setFrame(guides.area, display: false) }
        if !look.isShown {
            order(.below, relativeTo: panel.windowNumber)
            look.isShown = true
        }
        if look.isRidden != guides.isRidden { look.isRidden = guides.isRidden }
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
    var isRidden = false

    nonisolated deinit {}
}

private struct ScreenGuidesView: View {
    let look: ScreenGuidesLook

    var body: some View {
        ZStack {
            ScreenGuideLine(isRidden: look.isRidden).offset(x: -SpotTokens.windowGuideReach)
            ScreenGuideLine(isRidden: look.isRidden).offset(x: SpotTokens.windowGuideReach)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .mask(LinearGradient(stops: Self.fade, startPoint: .top, endPoint: .bottom))
        .modifier(SpotShownFade(isShown: look.isShown))
        .allowsHitTesting(false)
        .id(SpotLoadedTheme.shared.layout)
    }
}

private extension ScreenGuidesView {
    static let fade = [
        Gradient.Stop(color: .clear, location: 0),
        Gradient.Stop(color: SpotTheme.mask, location: SpotTokens.windowGuideFade),
        Gradient.Stop(color: SpotTheme.mask, location: 1 - SpotTokens.windowGuideFade),
        Gradient.Stop(color: .clear, location: 1)
    ]
}

private struct ScreenGuideLine: View {
    let isRidden: Bool

    var body: some View {
        ZStack {
            dashes(SpotTheme.guide, SpotTokens.windowGuideLine)
                .modifier(SpotShownFade(isShown: !isRidden))
            dashes(SpotTheme.accent, SpotTokens.windowGuideRiddenLine)
                .modifier(SpotShownFade(isShown: isRidden))
        }
        .frame(width: SpotTokens.windowGuideRiddenLine)
    }

    private func dashes(_ colour: some ShapeStyle, _ width: CGFloat) -> some View {
        ScreenGuideDash()
            .stroke(colour, style: StrokeStyle(lineWidth: width, dash: [SpotTokens.windowGuideDash, SpotTokens.windowGuideDashGap]))
            .shadow(color: SpotTheme.guideEdge, radius: SpotTokens.windowGuideShadow)
    }
}

private struct ScreenGuideDash: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.midX, y: rect.maxY))
        return path
    }
}
