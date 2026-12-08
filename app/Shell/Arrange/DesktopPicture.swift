import AppKit
import CoreVideo
import ImageIO
import IOSurface
import OpenspotCore

struct DesktopPicture: @unchecked Sendable {
    let surface: IOSurface
    let screen: CGRect
    let rect: CGRect

    init?(image: CGImage, screen: CGRect, rect: CGRect) {
        guard let surface = Self.surface(of: image) else { return nil }
        self.surface = surface
        self.screen = screen
        self.rect = rect
    }

    @MainActor
    static func read(for screen: NSScreen, in area: CGRect) async -> DesktopPicture? {
        await read(for: screen, in: area, share: 1, isOnStep: true) { $0 }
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
        await image(for: screen, share: SpotTokens.settingsLookWallShare) { $0 }
    }

    @MainActor
    static func blurred(for screen: NSScreen) async -> CGImage? {
        await image(for: screen, share: SpotTokens.settingsLookWallShare) { $0.softened(sigma: SpotTokens.settingsStageBlur) }
    }

    @MainActor
    private static func read(for screen: NSScreen, in area: CGRect, share: CGFloat, isOnStep: Bool = false, finish: @escaping @Sendable (CGImage) -> CGImage?) async -> DesktopPicture? {
        guard let url = NSWorkspace.shared.desktopImageURL(for: screen) else { return nil }
        let frame = screen.frame
        let side = max(frame.width, frame.height) * screen.backingScaleFactor * share
        let rect = CGRect(x: frame.minX - area.minX, y: area.maxY - frame.maxY, width: frame.width, height: frame.height)
        return await Task.detached(priority: .userInitiated) {
            decode(url, side: side, isOnStep: isOnStep).flatMap(finish).flatMap { DesktopPicture(image: $0, screen: frame, rect: rect) }
        }.value
    }

    @MainActor
    private static func image(for screen: NSScreen, share: CGFloat, finish: @escaping @Sendable (CGImage) -> CGImage?) async -> CGImage? {
        guard let url = NSWorkspace.shared.desktopImageURL(for: screen) else { return nil }
        let side = max(screen.frame.width, screen.frame.height) * screen.backingScaleFactor * share
        return await Task.detached(priority: .userInitiated) { decode(url, side: side, isOnStep: false).flatMap(finish) }.value
    }

    nonisolated private static func decode(_ url: URL, side: CGFloat, isOnStep: Bool) -> CGImage? {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil) else { return nil }
        let options: [CFString: Any] = [
            kCGImageSourceCreateThumbnailFromImageAlways: true,
            kCGImageSourceCreateThumbnailWithTransform: true,
            kCGImageSourceShouldCacheImmediately: true,
            kCGImageSourceThumbnailMaxPixelSize: isOnStep ? step(of: source, atLeast: side) : Int(side.rounded(.up)),
        ]
        return CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    }

    nonisolated private static func step(of source: CGImageSource, atLeast side: CGFloat) -> Int {
        guard let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? Int, let height = properties[kCGImagePropertyPixelHeight] as? Int else { return Int(side.rounded(.up)) }
        let long = max(width, height)
        var factor = 1
        while factor < 8, CGFloat(long / (factor * 2)) >= side { factor *= 2 }
        return factor == 1 ? Int(side.rounded(.up)) : (long + factor - 1) / factor
    }

    nonisolated private static func surface(of image: CGImage) -> IOSurface? {
        let space = image.colorSpace.flatMap { $0.model == .rgb ? $0 : nil } ?? CGColorSpaceCreateDeviceRGB()
        guard let surface = IOSurface(properties: [.width: image.width, .height: image.height, .bytesPerElement: 4, .pixelFormat: kCVPixelFormatType_32BGRA]) else { return nil }
        surface.lock(options: [], seed: nil)
        defer { surface.unlock(options: [], seed: nil) }
        let info = CGImageAlphaInfo.premultipliedFirst.rawValue | CGBitmapInfo.byteOrder32Little.rawValue
        guard let context = CGContext(data: surface.baseAddress, width: image.width, height: image.height, bitsPerComponent: 8, bytesPerRow: surface.bytesPerRow, space: space, bitmapInfo: info) else { return nil }
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        if let colours = space.copyPropertyList() { IOSurfaceSetValue(surface, kIOSurfaceColorSpace, colours) }
        return surface
    }
}
