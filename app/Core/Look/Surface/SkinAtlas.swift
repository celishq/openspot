import CoreGraphics
import Foundation
import ImageIO

public struct SkinAtlas: @unchecked Sendable {
    public struct Facts: Equatable, Sendable {
        public let aspect: Double
        public let tile: Double
        public let grain: Double
        public let light: Double
        private static let veryLight = 0.65

        public init(aspect: Double, tile: Double, grain: Double, light: Double = 0) {
            self.aspect = aspect
            self.tile = tile
            self.grain = grain
            self.light = light
        }

        public var isLight: Bool { light > Self.veryLight }
    }

    public struct Key: Hashable, Sendable {
        public let picture: URL?
        public let fill: HexColor?
        public let isSewn: Bool
        public let isSoft: Bool

        init(picture: URL, isSewn: Bool, isSoft: Bool) {
            self.picture = picture
            fill = nil
            self.isSewn = isSewn
            self.isSoft = isSoft
        }

        init(fill: HexColor, isSoft: Bool) {
            picture = nil
            self.fill = fill
            isSewn = false
            self.isSoft = isSoft
        }
    }

    private static let side = 1024
    private static let sewnFrom = 1250
    private static let margin = 0.04
    private static let mostPixels = 4096
    private static let largest = 100_000_000.0

    public let image: CGImage
    public let facts: Facts

    public static func read(_ key: Key) -> SkinAtlas? {
        if let fill = key.fill { return filled(fill, isSoft: key.isSoft) }
        guard let picture = key.picture, let photo = Photo(picture) else { return nil }
        let pixels = key.isSewn ? SkinTexture.sewn(photo.pixels(sewnFrom), from: sewnFrom, to: side) : photo.pixels(side)
        let texture = SkinTexture(pixels: pixels, side: side, aspect: photo.aspect, wraps: key.isSewn)
        guard let image = texture.atlas(isSoft: key.isSoft) else { return nil }
        let tile = min(max(Double(photo.shortest) / 2, 300), 500) * Double(side) / Double(sewnFrom)
        return SkinAtlas(image: image, facts: Facts(aspect: photo.aspect, tile: tile, grain: min(max((texture.coherence - 0.32) / 0.25, 0), 1), light: texture.brightness))
    }

    private static func filled(_ fill: HexColor, isSoft: Bool) -> SkinAtlas? {
        let pixel = [fill.red, fill.green, fill.blue].map { UInt8((min(max($0, 0), 1) * 255).rounded()) } + [255]
        let pixels = Array([[UInt8]](repeating: pixel, count: side * side).joined())
        let texture = SkinTexture(pixels: pixels, side: side, aspect: 1, wraps: true)
        guard let image = texture.atlas(isSoft: isSoft) else { return nil }
        return SkinAtlas(image: image, facts: Facts(aspect: 1, tile: Double(side), grain: 0, light: texture.brightness))
    }

    public static func readFacts(of picture: URL) -> SkinTexture.Facts? {
        Photo(picture).map { SkinTexture(pixels: $0.pixels(side), side: side, aspect: $0.aspect, wraps: false).facts }
    }

    public static func readPhoto(_ picture: URL, pixels: Int) -> CGImage? {
        Photo(picture, most: pixels)?.image
    }

    private struct Photo {
        let image: CGImage
        let shortest: Int

        var aspect: Double { Double(image.width) / Double(image.height) }

        init?(_ url: URL, most: Int = SkinAtlas.mostPixels) {
            let options: [CFString: Any] = [
                kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceCreateThumbnailWithTransform: true, kCGImageSourceThumbnailMaxPixelSize: most
            ]
            guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
                  let facts = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
                  let wide = facts[kCGImagePropertyPixelWidth] as? Double, let tall = facts[kCGImagePropertyPixelHeight] as? Double, wide * tall <= SkinAtlas.largest,
                  let whole = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary) else { return nil }
            shortest = min(whole.width, whole.height)
            let cut = (Double(shortest) * SkinAtlas.margin).rounded()
            let room = CGRect(x: cut, y: cut, width: Double(whole.width) - 2 * cut, height: Double(whole.height) - 2 * cut)
            guard room.width > 1, room.height > 1, let image = whole.cropping(to: room) else { return nil }
            self.image = image
        }

        func pixels(_ side: Int) -> [UInt8] {
            var bytes = [UInt8](repeating: 255, count: side * side * 4)
            bytes.withUnsafeMutableBytes { buffer in
                guard let space = CGColorSpace(name: CGColorSpace.sRGB), let context = CGContext(
                    data: buffer.baseAddress, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side * 4, space: space,
                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
                ) else { return }
                context.setFillColor(CGColor(gray: 1, alpha: 1))
                context.fill(CGRect(x: 0, y: 0, width: side, height: side))
                context.interpolationQuality = .high
                context.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))
            }
            return bytes
        }
    }
}

extension Skin {
    public var atlas: SkinAtlas.Key? {
        picture.map { SkinAtlas.Key(picture: $0, isSewn: lay == .pieces, isSoft: material == .soft) }
    }

    public var plainAtlas: SkinAtlas.Key? {
        picture.map { SkinAtlas.Key(picture: $0, isSewn: false, isSoft: false) }
    }

    public func atlas(filling colour: HexColor?) -> SkinAtlas.Key? {
        guard picture == nil else { return atlas }
        guard material != .flat, let colour else { return nil }
        return SkinAtlas.Key(fill: colour, isSoft: material == .soft)
    }
}
