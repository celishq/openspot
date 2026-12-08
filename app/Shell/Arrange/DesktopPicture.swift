import AppKit
import ImageIO
import OpenspotCore

enum DesktopPicture {
    @MainActor
    static func small(for screen: NSScreen) async -> CGImage? {
        await image(for: screen, share: SpotTokens.settingsLookWallShare) { $0 }
    }

    @MainActor
    static func blurred(for screen: NSScreen) async -> CGImage? {
        await image(for: screen, share: SpotTokens.settingsLookWallShare) { $0.softened(sigma: SpotTokens.settingsStageBlur) }
    }

    @MainActor
    private static func image(for screen: NSScreen, share: CGFloat, finish: @escaping @Sendable (CGImage) -> CGImage?) async -> CGImage? {
        guard let url = NSWorkspace.shared.desktopImageURL(for: screen) else { return nil }
        let side = max(screen.frame.width, screen.frame.height) * screen.backingScaleFactor * share
        return await Task.detached(priority: .userInitiated) { decode(url, side: side).flatMap(finish) }.value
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
