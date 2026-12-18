import AppKit
import OpenspotCore
import UniformTypeIdentifiers

@MainActor
final class SpotIconStore {
    static let shared = SpotIconStore()

    nonisolated private static let pixels = 72
    private static let byteLimit = 4 << 20

    private let bitmaps = PictureCache(byteLimit: SpotIconStore.byteLimit)
    private let drawing = OperationQueue()

    private init() {
        drawing.maxConcurrentOperationCount = 4
        drawing.qualityOfService = .userInteractive
    }

    func cachedNative(_ path: String, pixels: Int) -> CGImage? {
        bitmaps.cached("native:\(pixels):\(path)")
    }

    func native(_ path: String, pixels: Int) async -> CGImage? {
        await bitmaps.image("native:\(pixels):\(path)") {
            Task {
                await drawn {
                    var rect = NSRect(x: 0, y: 0, width: pixels, height: pixels)
                    return NSWorkspace.shared.icon(forFile: path).cgImage(forProposedRect: &rect, context: nil, hints: nil)
                }
            }
        }
    }

    func cachedSharp(_ path: String, pixels: Int) -> CGImage? {
        bitmaps.cached("sharp:\(pixels):\(path)")
    }

    func sharp(_ path: String, pixels: Int) async -> CGImage? {
        await bitmaps.image("sharp:\(pixels):\(path)") {
            Task {
                guard let kept = await WebPictures.shared.path(of: path) else { return nil }
                return await drawn { Self.picture(kept, pixels: pixels) }
            }
        }
    }

    func cached(_ icon: Icon) -> CGImage? {
        bitmaps.cached(icon.pictureID)
    }

    func image(_ icon: Icon) async -> CGImage? {
        await bitmaps.image(icon.pictureID) { Task { await draw(icon) } }
    }

    func prepare(_ items: [SpotItem]) async {
        let icons = Set(items.compactMap(\.picture).filter(\.isPicture))
        await withTaskGroup(of: Void.self) { group in
            for icon in icons {
                group.addTask { await self.prepare(icon) }
            }
        }
    }

    private func prepare(_ icon: Icon) async {
        if let logo = icon.logo {
            _ = await sharp(logo.art, pixels: Int(SpotTokens.attachmentCard * SpotTokens.pictureScale))
        } else {
            _ = await image(icon)
        }
    }

    private func draw(_ icon: Icon) async -> CGImage? {
        if let path = icon.video {
            guard let kept = await WebPictures.shared.path(of: path) else { return nil }
            return await firstStill(kept)
        }
        if let path = icon.image {
            guard let kept = await WebPictures.shared.path(of: path) else { return nil }
            return await drawn { Self.picture(kept, pixels: Self.pixels) }
        }
        switch icon.fileIcon {
        case .file(let path): return await drawn { Self.bodied(NSWorkspace.shared.icon(forFile: path)) }
        case .type(let suffix): return await drawn { Self.bodied(NSWorkspace.shared.icon(for: UTType(filenameExtension: suffix) ?? .data)) }
        case nil: return nil
        }
    }

    private func firstStill(_ path: String) async -> CGImage? {
        guard let frame = await VideoFile(path: path).firstStill(side: Self.pixels) else { return nil }
        return await drawn { Self.picture(frame, pixels: Self.pixels) }
    }

    private func drawn(_ picture: @escaping @Sendable () -> CGImage?) async -> CGImage? {
        await withCheckedContinuation { continuation in
            drawing.addOperation { continuation.resume(returning: picture()) }
        }
    }

    private nonisolated static func picture(_ path: String, pixels: Int) -> CGImage? {
        PictureFile(path: path).image(shortSide: pixels).flatMap { picture($0, pixels: pixels) }
    }

    private nonisolated static func picture(_ image: CGImage, pixels: Int) -> CGImage? {
        let picture = NSImage(cgImage: image, size: .zero)
        return square(picture, in: fitted(picture.size, side: CGFloat(pixels)), side: pixels)?.makeImage()
    }

    private nonisolated static func fitted(_ size: NSSize, side: CGFloat) -> NSRect {
        let scale = min(side / max(size.width, 1), side / max(size.height, 1))
        let width = size.width * scale
        let height = size.height * scale
        return NSRect(x: (side - width) / 2, y: (side - height) / 2, width: width, height: height)
    }

    private nonisolated static func bodied(_ source: NSImage) -> CGImage? {
        let side = pixels * 2
        guard let whole = square(source, in: NSRect(x: 0, y: 0, width: side, height: side), side: side), let data = whole.data,
              let image = whole.makeImage(), let small = canvas(side: pixels) else { return nil }
        let bytes = data.bindMemory(to: UInt8.self, capacity: whole.bytesPerRow * side)
        let alpha = (0..<side * side).map { bytes[($0 / side) * whole.bytesPerRow + ($0 % side) * 4 + 3] }
        let frame = IconBody(alpha: alpha, side: side).frame(in: CGFloat(pixels))
        small.interpolationQuality = .high
        small.draw(image, in: CGRect(x: frame.minX, y: CGFloat(pixels) - frame.maxY, width: frame.width, height: frame.height))
        return small.makeImage()
    }

    private nonisolated static func canvas(side: Int) -> CGContext? {
        CGContext(
            data: nil,
            width: side,
            height: side,
            bitsPerComponent: 8,
            bytesPerRow: 0,
            space: CGColorSpace(name: CGColorSpace.sRGB)!,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )
    }

    private nonisolated static func square(_ source: NSImage, in rect: NSRect, side: Int = pixels) -> CGContext? {
        guard let context = canvas(side: side) else { return nil }
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: false)
        source.draw(in: rect)
        NSGraphicsContext.restoreGraphicsState()
        return context
    }
}
