import AppKit
import AVFoundation
import CoreImage
import ImageIO
import OpenspotCore

@MainActor
final class SpotPictureStore {
    static let shared = SpotPictureStore()

    struct Key: Hashable, Sendable {
        let path: String
        let changed: Double?
    }

    final class Shape {
        let image: NSImage
        let isTinted: Bool

        init(_ image: NSImage, isTinted: Bool) {
            self.image = image
            self.isTinted = isTinted
        }
    }

    private final class Bitmap {
        let image: CGImage

        init(_ image: CGImage) {
            self.image = image
        }
    }

    private static var shortSide: Int { Int(max(SpotTokens.panelWidth, SpotTokens.sheetMaxHeight) * SpotTokens.pictureScale) }
    private static let byteLimit = 16 << 20

    private let bitmaps = NSCache<NSString, AnyObject>()
    private let shapes = NSCache<NSString, Shape>()
    private var loads: [Key: Task<CGImage?, Never>] = [:]
    private var softLoads: [Key: Task<CGImage?, Never>] = [:]
    private var frameLoads: [Key: Task<PictureFrames?, Never>] = [:]
    private var stillLoads: [Key: Task<PictureFrames?, Never>] = [:]

    private init() {
        bitmaps.totalCostLimit = Self.byteLimit
        shapes.totalCostLimit = Self.byteLimit
    }

    func cached(_ key: Key) -> CGImage? {
        (bitmaps.object(forKey: Self.name(of: key)) as? Bitmap)?.image
    }

    func cachedFrames(_ key: Key) -> PictureFrames? {
        bitmaps.object(forKey: Self.name(of: key)) as? PictureFrames
    }

    func frames(_ key: Key) async -> PictureFrames? {
        if let frames = cachedFrames(key) { return frames }
        if let load = frameLoads[key] { return await load.value }
        let shortSide = Self.shortSide
        let bytes = Self.byteLimit
        let load = Task.detached(priority: .userInitiated) { await WebPictures.shared.path(of: key.path).flatMap { PictureFile(path: $0).readFrames(shortSide: shortSide, bytes: bytes) } }
        frameLoads[key] = load
        let frames = await load.value
        frameLoads[key] = nil
        if let frames { bitmaps.setObject(frames, forKey: Self.name(of: key), cost: frames.bytes) }
        return frames
    }

    func cachedStills(_ key: Key) -> PictureFrames? {
        bitmaps.object(forKey: Self.stillsName(of: key)) as? PictureFrames
    }

    func stills(_ key: Key) async -> PictureFrames? {
        if let frames = cachedStills(key) { return frames }
        if let load = stillLoads[key] { return await load.value }
        let side = Int((Double(Self.byteLimit / 2 / SpotTokens.videoStills) / 4).squareRoot())
        let load = Task.detached(priority: .userInitiated) { () -> PictureFrames? in
            guard let path = await WebPictures.shared.path(of: key.path) else { return nil }
            return await Self.stills(of: path, side: side)
        }
        stillLoads[key] = load
        let frames = await load.value
        stillLoads[key] = nil
        if let frames { bitmaps.setObject(frames, forKey: Self.stillsName(of: key), cost: frames.bytes) }
        return frames
    }

    func image(_ key: Key) async -> CGImage? {
        if let image = cached(key) { return image }
        if let load = loads[key] { return await load.value }
        let shortSide = Self.shortSide
        let load = Task.detached(priority: .userInitiated) { () -> CGImage? in
            guard let path = await WebPictures.shared.path(of: key.path) else { return nil }
            guard Thing.ContentType(ofPath: path) == .video else { return Self.picture(at: path, shortSide: shortSide) }
            return await Self.still(of: path, shortSide: shortSide)
        }
        loads[key] = load
        let image = await load.value
        loads[key] = nil
        if let image { bitmaps.setObject(Bitmap(image), forKey: Self.name(of: key), cost: image.bytesPerRow * image.height) }
        return image
    }

    func cachedShape(_ key: Key, colour: String) -> Shape? {
        shapes.object(forKey: Self.shapeName(of: key, colour: colour))
    }

    func shape(_ key: Key, colour: String) async -> Shape? {
        if let shape = cachedShape(key, colour: colour) { return shape }
        let read = await Task.detached(priority: .userInitiated) { () -> (data: Data, isTinted: Bool)? in
            guard let path = await WebPictures.shared.path(of: key.path), let data = FileManager.default.contents(atPath: path) else { return nil }
            guard let text = String(data: data, encoding: .utf8), text.contains(Self.currentColour) else { return (data, true) }
            return (Data(text.replacingOccurrences(of: Self.currentColour, with: colour).utf8), false)
        }.value
        guard let read, let image = NSImage(data: read.data) else { return nil }
        let shape = Shape(image, isTinted: read.isTinted)
        shapes.setObject(shape, forKey: Self.shapeName(of: key, colour: colour), cost: read.data.count)
        return shape
    }

    private nonisolated static let currentColour = "currentColor"

    private static func shapeName(of key: Key, colour: String) -> NSString {
        "\(colour)|" + (name(of: key) as String) as NSString
    }

    func cachedFitted(_ key: Key) -> (image: CGImage, backdrop: CGImage)? {
        guard let image = cached(key), let backdrop = (bitmaps.object(forKey: Self.softName(of: key)) as? Bitmap)?.image else { return nil }
        return (image, backdrop)
    }

    func fitted(_ key: Key) async -> (image: CGImage, backdrop: CGImage)? {
        if let fitted = cachedFitted(key) { return fitted }
        guard let image = await image(key) else { return nil }
        if let fitted = cachedFitted(key) { return fitted }
        let load = softLoads[key] ?? Task.detached(priority: .userInitiated) { Self.softened(image) }
        softLoads[key] = load
        let backdrop = await load.value
        softLoads[key] = nil
        guard let backdrop else { return nil }
        bitmaps.setObject(Bitmap(backdrop), forKey: Self.softName(of: key), cost: backdrop.bytesPerRow * backdrop.height)
        return (image, backdrop)
    }

    private nonisolated static func softened(_ image: CGImage) -> CGImage? {
        let scale = SpotTokens.peekBackdropSide / CGFloat(max(image.width, image.height, 1))
        let small = CIImage(cgImage: image).transformed(by: CGAffineTransform(scaleX: scale, y: scale))
        let soft = small.clampedToExtent().applyingGaussianBlur(sigma: SpotTokens.peekBackdropBlur).cropped(to: small.extent)
        return CIContext(options: [.cacheIntermediates: false]).createCGImage(soft, from: soft.extent)
    }

    private static func stillsName(of key: Key) -> NSString {
        "stills|" + (name(of: key) as String) as NSString
    }

    private static func softName(of key: Key) -> NSString {
        "soft|" + (name(of: key) as String) as NSString
    }

    private static func name(of key: Key) -> NSString {
        "\(shortSide)|\(key.changed ?? 0)|\(key.path)" as NSString
    }

    private nonisolated static func still(of path: String, shortSide: Int) async -> CGImage? {
        let still = AVAssetImageGenerator(asset: AVURLAsset(url: URL(fileURLWithPath: path)))
        still.appliesPreferredTrackTransform = true
        still.maximumSize = CGSize(width: shortSide * 2, height: shortSide * 2)
        return try? await still.image(at: .zero).image
    }

    private nonisolated static func stills(of path: String, side: Int) async -> PictureFrames? {
        let asset = AVURLAsset(url: URL(fileURLWithPath: path))
        guard let duration = try? await asset.load(.duration), duration.seconds > 0 else { return nil }
        let step = CMTimeMultiplyByRatio(duration, multiplier: 1, divisor: Int32(SpotTokens.videoStills))
        let still = AVAssetImageGenerator(asset: asset)
        still.appliesPreferredTrackTransform = true
        still.maximumSize = CGSize(width: side, height: side)
        still.requestedTimeToleranceBefore = CMTimeMultiplyByRatio(step, multiplier: 1, divisor: 2)
        still.requestedTimeToleranceAfter = still.requestedTimeToleranceBefore
        var images: [CGImage] = []
        for index in 0..<SpotTokens.videoStills {
            if let image = try? await still.image(at: CMTimeMultiply(step, multiplier: Int32(index))).image { images.append(image) }
        }
        guard images.count > 1, let first = images.first else { return nil }
        return PictureFrames(images: images, delays: Array(repeating: MotionTokens.videoStill, count: images.count), size: CGSize(width: first.width, height: first.height))
    }

    private nonisolated static func picture(at path: String, shortSide: Int) -> CGImage? {
        let url = URL(fileURLWithPath: path)
        if let source = CGImageSourceCreateWithURL(url as CFURL, nil), CGImageSourceGetCount(source) > 0 {
            let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any]
            let width = properties?[kCGImagePropertyPixelWidth] as? Int ?? 0
            let height = properties?[kCGImagePropertyPixelHeight] as? Int ?? 0
            let short = min(width, height)
            let long = max(width, height)
            let filled = short > shortSide ? long * shortSide / short : long
            let options: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true,
                kCGImageSourceCreateThumbnailWithTransform: true,
                kCGImageSourceShouldCacheImmediately: true,
                kCGImageSourceThumbnailMaxPixelSize: max(filled, 1)
            ]
            if let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) { return image }
        }
        guard let picture = NSImage(contentsOfFile: path), picture.size.width > 0, picture.size.height > 0 else { return nil }
        let size = picture.size
        let fill = max(1, min(CGFloat(shortSide) / min(size.width, size.height), CGFloat(2 * shortSide) / max(size.width, size.height)))
        var rect = CGRect(x: 0, y: 0, width: max((size.width * fill).rounded(), 1), height: max((size.height * fill).rounded(), 1))
        return picture.cgImage(forProposedRect: &rect, context: nil, hints: nil)
    }
}
