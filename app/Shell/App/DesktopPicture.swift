import AppKit
import ImageIO

struct DesktopPicture: @unchecked Sendable {
    let image: CGImage
    let screen: CGRect
    let rect: CGRect

    @MainActor
    static func read(for screen: NSScreen, in area: CGRect) async -> DesktopPicture? {
        guard let url = NSWorkspace.shared.desktopImageURL(for: screen) else { return nil }
        let frame = screen.frame
        let side = max(frame.width, frame.height) * screen.backingScaleFactor
        let rect = CGRect(x: frame.minX - area.minX, y: area.maxY - frame.maxY, width: frame.width, height: frame.height)
        let image = await Task.detached(priority: .userInitiated) { decode(url, side: side) }.value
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
