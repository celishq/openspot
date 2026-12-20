import AppKit

extension NSWindow {
    func still(of rect: CGRect) -> CGImage? {
        guard let root = contentView, !rect.isEmpty else { return nil }
        let ground = root.convert(rect, to: nil)
        let pane = root.glasses.first(where: { $0.convert($0.bounds, to: nil).contains(CGPoint(x: ground.midX, y: ground.midY)) })?.contentView ?? root
        let shown = pane.convert(ground, from: nil)
        guard let bitmap = pane.bitmapImageRepForCachingDisplay(in: shown) else { return nil }
        pane.cacheDisplay(in: shown, to: bitmap)
        return LayerPicture(size: rect.size, in: self).image {
            bitmap.draw(in: CGRect(origin: .zero, size: rect.size), from: .zero, operation: .copy, fraction: 1, respectFlipped: true, hints: nil)
        }
    }
}

private extension NSView {
    var glasses: [NSGlassEffectView] {
        (self as? NSGlassEffectView).map { [$0] } ?? subviews.flatMap(\.glasses)
    }
}
