import AppKit
import ImageIO
import OpenspotCore

@MainActor
final class SpotPictureStore {
    static let shared = SpotPictureStore()

    struct Key: Hashable, Sendable {
        let path: String
        let changed: Double?
        let isVideo: Bool
        let moves: Bool

        init(path: String, changed: Double?) {
            self.path = path
            self.changed = changed
            isVideo = Thing.ContentType(ofPath: path) == .video
            moves = isVideo || PictureFrames.moves(path)
        }
    }

    final class Shape: Sendable {
        let image: NSImage
        let isTinted: Bool
        let bytes: Int

        init(_ image: NSImage, isTinted: Bool, bytes: Int) {
            self.image = image
            self.isTinted = isTinted
            self.bytes = bytes
        }
    }

    private static var shortSide: Int { Int(max(SpotTokens.panelWidth, SpotTokens.sheetMaxHeight) * SpotTokens.pictureScale) }
    private static let byteLimit = 16 << 20

    private let bitmaps = PictureCache(byteLimit: SpotPictureStore.byteLimit)
    private let shapes = PictureCache(byteLimit: SpotPictureStore.byteLimit)

    private init() {}

    func cached(_ key: Key) -> CGImage? {
        bitmaps.cached(Self.name(of: key))
    }

    func cachedFrames(_ key: Key) -> PictureFrames? {
        bitmaps.cached(Self.framesName(of: key))
    }

    func frames(_ key: Key) async -> PictureFrames? {
        let shortSide = Self.shortSide
        let bytes = Self.byteLimit
        let side = Int((Double(bytes / 2 / SpotTokens.videoStills) / 4).squareRoot())
        return await bitmaps.value(Self.framesName(of: key), cost: \.bytes) {
            Task.detached(priority: .userInitiated) { () -> PictureFrames? in
                guard let path = await WebPictures.shared.path(of: key.path) else { return nil }
                guard key.isVideo else { return PictureFile(path: path).readFrames(shortSide: shortSide, bytes: bytes) }
                return await VideoFile(path: path).stills(side: side)
            }
        }
    }

    func image(_ key: Key) async -> CGImage? {
        let shortSide = Self.shortSide
        return await bitmaps.image(Self.name(of: key)) {
            key.isVideo ? Task { await frames(key)?.images.first } : Task.detached(priority: .userInitiated) { () -> CGImage? in
                guard let path = await WebPictures.shared.path(of: key.path) else { return nil }
                return Self.picture(at: path, shortSide: shortSide)
            }
        }
    }

    func loadIcons(of parts: SheetParts) async {
        for node in parts.tree.nodes.values {
            guard let path = node.icon?.image else { continue }
            let key = Key(path: path, changed: parts.pictureTimes[path])
            if let ink = node.style.ink {
                _ = await shape(key, colour: NodeLook.colour(of: ink).hex(in: SpotTheme.isDark(NSApp.effectiveAppearance) ? .dark : .light))
            } else {
                _ = await image(key)
            }
        }
    }

    func cachedShape(_ key: Key, colour: String) -> Shape? {
        shapes.cached(Self.shapeName(of: key, colour: colour))
    }

    func shape(_ key: Key, colour: String) async -> Shape? {
        await shapes.value(Self.shapeName(of: key, colour: colour), cost: \.bytes) {
            Task.detached(priority: .userInitiated) { () -> Shape? in
                guard let path = await WebPictures.shared.path(of: key.path), let data = FileManager.default.contents(atPath: path) else { return nil }
                guard let text = String(data: data, encoding: .utf8), text.contains(Self.currentColour) else { return NSImage(data: data).map { Shape($0, isTinted: true, bytes: data.count) } }
                let tinted = Data(text.replacingOccurrences(of: Self.currentColour, with: colour).utf8)
                return NSImage(data: tinted).map { Shape($0, isTinted: false, bytes: tinted.count) }
            }
        }
    }

    private nonisolated static let currentColour = "currentColor"

    private static func shapeName(of key: Key, colour: String) -> String {
        "\(colour)|" + name(of: key)
    }

    func cachedFitted(_ key: Key) -> (image: CGImage, backdrop: CGImage)? {
        guard let image = cached(key), let backdrop: CGImage = bitmaps.cached(Self.softName(of: key)) else { return nil }
        return (image, backdrop)
    }

    func fitted(_ key: Key) async -> (image: CGImage, backdrop: CGImage)? {
        if let fitted = cachedFitted(key) { return fitted }
        guard let image = await image(key) else { return nil }
        guard let backdrop = await bitmaps.image(Self.softName(of: key), load: { Task.detached(priority: .userInitiated) { Self.softened(image) } }) else { return nil }
        return (image, backdrop)
    }

    private nonisolated static func softened(_ image: CGImage) -> CGImage? {
        image.softened(toSide: SpotTokens.peekBackdropSide, sigma: SpotTokens.peekBackdropBlur)
    }

    private static func framesName(of key: Key) -> String {
        "frames|" + name(of: key)
    }

    private static func softName(of key: Key) -> String {
        "soft|" + name(of: key)
    }

    private static func name(of key: Key) -> String {
        "\(shortSide)|\(key.changed ?? 0)|\(key.path)"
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
