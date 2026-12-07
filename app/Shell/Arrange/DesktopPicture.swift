import AppKit
import ImageIO
import OpenspotCore

struct DesktopPicture: @unchecked Sendable {
    let image: CGImage
    let screen: CGRect
    let rect: CGRect

    @MainActor
    static func read(for screen: NSScreen, in area: CGRect) async -> DesktopPicture? {
        await read(for: screen, in: area, share: 1) { $0 }
    }

    @MainActor
    static func soft(for screen: NSScreen, in area: CGRect) async -> DesktopPicture? {
        await read(for: screen, in: area, share: SpotTokens.coverShare) {
            $0.softened(sigma: SpotTokens.coverBlur)
        }
    }

    @MainActor
    static func glimpse(for screen: NSScreen, in area: CGRect) async -> DesktopPicture? {
        await read(for: screen, in: area, share: SpotTokens.coverGlimpseShare) {
            $0.softened(sigma: SpotTokens.coverGlimpseBlur)
        }
    }

    @MainActor
    static func small(for screen: NSScreen) async -> CGImage? {
        await read(for: screen, in: screen.frame, share: SpotTokens.settingsLookWallShare) { $0 }?.image
    }

    @MainActor
    static func blurred(for screen: NSScreen) async -> CGImage? {
        await read(for: screen, in: screen.frame, share: SpotTokens.settingsLookWallShare) { $0.softened(sigma: SpotTokens.settingsStageBlur) }?.image
    }

    @MainActor
    private static func read(for screen: NSScreen, in area: CGRect, share: CGFloat, finish: @escaping @Sendable (CGImage) -> CGImage?) async -> DesktopPicture? {
        guard let url = NSWorkspace.shared.desktopImageURL(for: screen) else { return nil }
        let frame = screen.frame
        let side = max(frame.width, frame.height) * screen.backingScaleFactor * share
        let rect = CGRect(x: frame.minX - area.minX, y: area.maxY - frame.maxY, width: frame.width, height: frame.height)
        let image = await Task.detached(priority: .userInitiated) { decode(url, side: side).flatMap(finish) }.value
        return image.map { DesktopPicture(image: $0, screen: frame, rect: rect) }
    }

    nonisolated private static func decode(_ url: URL, side: CGFloat) -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: Int(side.rounded(.up)),
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }
}
