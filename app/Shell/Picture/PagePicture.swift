import AppKit
import OpenspotCore
import SwiftUI

@MainActor
enum PagePicture {
    private static let settle = 1.5
    private static let far = CGPoint(x: -9000, y: -9000)

    static func still(_ view: some View) -> some View {
        view.spotStill()
    }

    static func save(_ window: AppWindow, to path: String, isLight: Bool, flattensGlass: Bool = false) {
        window.appearance = NSAppearance(named: isLight ? .aqua : .darkAqua)
        window.setFrameOrigin(far)
        window.orderBack(nil)
        DispatchQueue.main.asyncAfter(deadline: .now() + settle) {
            MainActor.assumeIsolated {
                let shown = window.attachedSheet ?? window
                guard let frame = shown.contentView?.superview, let bitmap = frame.bitmapImageRepForCachingDisplay(in: frame.bounds) else { exit(1) }
                if flattensGlass {
                    if #available(macOS 26.0, *) { glasses(in: frame).forEach(flatten) }
                    for part in frame.subviews where part !== shown.contentView && part.subviews.isEmpty { part.isHidden = true }
                    pockets(in: frame).forEach { $0.isHidden = true }
                }
                frame.cacheDisplay(in: frame.bounds, to: bitmap)
                if flattensGlass { ground(bitmap, isLight: isLight) }
                exit(FileManager.default.createFile(atPath: path, contents: bitmap.representation(using: .png, properties: [:])) ? 0 : 1)
            }
        }
    }

    private static func ground(_ bitmap: NSBitmapImageRep, isLight: Bool) {
        guard let picture = bitmap.cgImage, let context = NSGraphicsContext(bitmapImageRep: bitmap) else { return }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = context
        NSAppearance(named: isLight ? .aqua : .darkAqua)?.performAsCurrentDrawingAppearance {
            let rect = CGRect(origin: .zero, size: bitmap.size)
            NSColor.windowBackgroundColor.setFill()
            rect.fill()
            context.cgContext.draw(picture, in: rect)
        }
        NSGraphicsContext.restoreGraphicsState()
    }

    @available(macOS 26.0, *)
    private static func flatten(_ glass: NSGlassEffectView) {
        guard let content = glass.contentView else { return }
        for part in glass.subviews where !content.isDescendant(of: part) {
            part.isHidden = true
        }
    }

    private static func pockets(in view: NSView) -> [NSView] {
        let name = String(describing: type(of: view))
        if name.contains("Backdrop") || name.contains("ScrollPocket") { return [view] }
        return view.subviews.flatMap(pockets(in:))
    }

    @available(macOS 26.0, *)
    private static func glasses(in view: NSView) -> [NSGlassEffectView] {
        guard !view.isHidden else { return [] }
        if let glass = view as? NSGlassEffectView { return [glass] }
        return view.subviews.flatMap(glasses(in:))
    }
}
