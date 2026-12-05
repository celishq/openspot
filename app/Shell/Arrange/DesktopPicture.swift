import Accelerate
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
    static func glimpse(for screen: NSScreen, in area: CGRect) async -> DesktopPicture? {
        await read(for: screen, in: area, share: SpotTokens.coverGlimpseShare, finish: softened)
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

    nonisolated private static func softened(_ image: CGImage) -> CGImage? {
        let side = SpotTokens.coverGlimpseBlur
        guard var format = vImage_CGImageFormat(bitsPerComponent: 8, bitsPerPixel: 32, colorSpace: image.colorSpace ?? CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGBitmapInfo(rawValue: CGImageAlphaInfo.premultipliedFirst.rawValue)),
              var picture = try? vImage_Buffer(cgImage: image, format: format) else { return nil }
        defer { picture.free() }
        guard var spread = try? vImage_Buffer(width: Int(picture.width), height: Int(picture.height), bitsPerPixel: format.bitsPerPixel) else { return nil }
        defer { spread.free() }
        vImageTentConvolve_ARGB8888(&picture, &spread, nil, 0, 0, side, side, nil, vImage_Flags(kvImageEdgeExtend))
        vImageTentConvolve_ARGB8888(&spread, &picture, nil, 0, 0, side, side, nil, vImage_Flags(kvImageEdgeExtend))
        return try? picture.createCGImage(format: format)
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
