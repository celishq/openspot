import AppKit

extension NSWindow {
    func still(of rect: CGRect) -> CGImage? {
        guard let view = contentView, !rect.isEmpty else { return nil }
        view.layoutSubtreeIfNeeded()
        guard let bitmap = view.bitmapImageRepForCachingDisplay(in: rect) else { return nil }
        view.cacheDisplay(in: rect, to: bitmap)
        return LayerPicture(size: rect.size, in: self).image {
            bitmap.draw(in: CGRect(origin: .zero, size: rect.size), from: .zero, operation: .copy, fraction: 1, respectFlipped: true, hints: nil)
        }
    }
}
