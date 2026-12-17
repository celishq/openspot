import AppKit
import OpenspotCore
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
    private var loads: [FileIcon: Task<CGImage?, Never>] = [:]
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

    func cached(_ icon: FileIcon) -> CGImage? {
        bitmaps.object(forKey: Self.name(of: icon))?.image
    }

    func image(_ icon: FileIcon) async -> CGImage? {
        if let image = cached(icon) { return image }
        if let load = loads[icon] { return await load.value }
        let load = Task { await draw(icon) }
        loads[icon] = load
        let image = await load.value
        loads[icon] = nil
        if let image { bitmaps.setObject(Bitmap(image), forKey: Self.name(of: icon), cost: image.bytesPerRow * image.height) }
        return image
    }

    func prepare(_ items: [SpotItem]) async {
        let icons = Set(items.compactMap(\.icon))
        await withTaskGroup(of: Void.self) { group in
            for icon in icons where cached(icon) == nil {
                group.addTask { _ = await self.image(icon) }
            }
        }
    }

    private func draw(_ icon: FileIcon) async -> CGImage? {
        var file = icon
        if case .image(let path) = icon {
            guard let kept = await WebPictures.shared.path(of: path) else { return nil }
            file = .image(kept)
        }
        let drawn = file
        return await withCheckedContinuation { continuation in
            drawing.addOperation {
                continuation.resume(returning: Self.bitmap(of: drawn))
            }
        }
    }

    private static func name(of icon: FileIcon) -> NSString {
        switch icon {
        case .file(let path): "file:\(path)" as NSString
        case .type(let suffix): "type:\(suffix)" as NSString
        case .image(let path): "image:\(path)" as NSString
        case .logo(let logo): "logo:\(logo.name)" as NSString
        }
    }

    private nonisolated static func bitmap(of icon: FileIcon) -> CGImage? {
        switch icon {
        case .file(let path): bodied(NSWorkspace.shared.icon(forFile: path))
        case .type(let suffix): bodied(NSWorkspace.shared.icon(for: UTType(filenameExtension: suffix) ?? .data))
        case .image(let path): picture(path, pixels: pixels)
        case .logo(let logo): tile(of: logo)
        }
    }

    private nonisolated static func picture(_ path: String, pixels: Int) -> CGImage? {
        NSImage(contentsOfFile: path).flatMap { square($0, in: fitted($0.size, side: CGFloat(pixels)), side: pixels)?.makeImage() }
    }

    private nonisolated static func tile(of logo: Logo) -> CGImage? {
        guard let mark = picture(logo.art, pixels: pixels), let context = canvas(side: pixels) else { return nil }
        let whole = CGFloat(pixels)
        let body = CGRect(x: 0, y: 0, width: whole, height: whole).insetBy(dx: whole * (1 - IconBody.share) / 2, dy: whole * (1 - IconBody.share) / 2)
        context.addPath(SpotRoundShape(radius: body.width * SpotTokens.pageTileCorner).path(in: body).cgPath)
        context.clip()
        context.setFillColor(logo.paint)
        context.fill(body)
        context.draw(mark, in: body)
        return context.makeImage()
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
