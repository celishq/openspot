import AppKit
import OpenspotCore
import QuickLookThumbnailing
import UniformTypeIdentifiers

@MainActor
final class SpotIconStore {
    static let shared = SpotIconStore()

    nonisolated private static let pixels = 72
    private static let byteLimit = 4 << 20

    private final class Bitmap {
        let image: CGImage

        init(_ image: CGImage) {
            self.image = image
        }
    }

    private let bitmaps = NSCache<NSString, Bitmap>()
    private var loads: [String: Task<CGImage?, Never>] = [:]
    private let drawing = OperationQueue()

    private init() {
        bitmaps.totalCostLimit = Self.byteLimit
        drawing.maxConcurrentOperationCount = 4
        drawing.qualityOfService = .userInteractive
    }

    func cachedNative(_ path: String, pixels: Int) -> CGImage? {
        bitmaps.object(forKey: "native:\(pixels):\(path)" as NSString)?.image
    }

    func native(_ path: String, pixels: Int) async -> CGImage? {
        if let image = cachedNative(path, pixels: pixels) { return image }
        let image = await withCheckedContinuation { continuation in
            drawing.addOperation {
                var rect = NSRect(x: 0, y: 0, width: pixels, height: pixels)
                continuation.resume(returning: NSWorkspace.shared.icon(forFile: path).cgImage(forProposedRect: &rect, context: nil, hints: nil))
            }
        }
        if let image { bitmaps.setObject(Bitmap(image), forKey: "native:\(pixels):\(path)" as NSString, cost: image.bytesPerRow * image.height) }
        return image
    }

    func cachedSharp(_ path: String, pixels: Int) -> CGImage? {
        bitmaps.object(forKey: "sharp:\(pixels):\(path)" as NSString)?.image
    }

    func sharp(_ path: String, pixels: Int) async -> CGImage? {
        if let image = cachedSharp(path, pixels: pixels) { return image }
        guard let kept = await WebPictures.shared.path(of: path) else { return nil }
        let image = await withCheckedContinuation { continuation in
            drawing.addOperation { continuation.resume(returning: Self.picture(kept, pixels: pixels)) }
        }
        if let image { bitmaps.setObject(Bitmap(image), forKey: "sharp:\(pixels):\(path)" as NSString, cost: image.bytesPerRow * image.height) }
        return image
    }

    func cached(_ icon: Icon) -> CGImage? {
        bitmaps.object(forKey: icon.pictureID as NSString)?.image
    }

    func image(_ icon: Icon) async -> CGImage? {
        if let image = cached(icon) { return image }
        let name = icon.pictureID
        if let load = loads[name] { return await load.value }
        let load = Task { await draw(icon) }
        loads[name] = load
        let image = await load.value
        loads[name] = nil
        if let image { bitmaps.setObject(Bitmap(image), forKey: name as NSString, cost: image.bytesPerRow * image.height) }
        return image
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
        if let path = icon.image {
            guard let kept = await WebPictures.shared.path(of: path) else { return nil }
            if Thing.ContentType(ofPath: kept) == .video { return await thumbnail(kept) }
            return await drawn { Self.picture(kept, pixels: Self.pixels) }
        }
        switch icon.fileIcon {
        case .file(let path): return await drawn { Self.bodied(NSWorkspace.shared.icon(forFile: path)) }
        case .type(let suffix): return await drawn { Self.bodied(NSWorkspace.shared.icon(for: UTType(filenameExtension: suffix) ?? .data)) }
        case nil: return nil
        }
    }

    private func thumbnail(_ path: String) async -> CGImage? {
        let side = CGFloat(Self.pixels)
        let request = QLThumbnailGenerator.Request(fileAt: URL(fileURLWithPath: path), size: CGSize(width: side, height: side), scale: 1, representationTypes: .thumbnail)
        guard let frame = try? await QLThumbnailGenerator.shared.generateBestRepresentation(for: request).cgImage else { return nil }
        return await drawn { Self.picture(NSImage(cgImage: frame, size: .zero), pixels: Self.pixels) }
    }

    private func drawn(_ picture: @escaping @Sendable () -> CGImage?) async -> CGImage? {
        await withCheckedContinuation { continuation in
            drawing.addOperation { continuation.resume(returning: picture()) }
        }
    }

    private nonisolated static func picture(_ path: String, pixels: Int) -> CGImage? {
        NSImage(contentsOfFile: path).flatMap { picture($0, pixels: pixels) }
    }

    private nonisolated static func picture(_ image: NSImage, pixels: Int) -> CGImage? {
        square(image, in: fitted(image.size, side: CGFloat(pixels)), side: pixels)?.makeImage()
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
