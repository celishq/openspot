import ImageIO
import Observation
import OpenspotCore
import SwiftUI

@MainActor @Observable
final class SpotSkinStickerFrames {
    struct Frames: Sendable {
        let images: [CGImage]
        let ends: [Double]
        let step: Double

        func image(at date: Date) -> CGImage {
            guard images.count > 1, let length = ends.last, length > 0 else { return images[0] }
            let time = date.timeIntervalSinceReferenceDate.truncatingRemainder(dividingBy: length)
            return images[ends.firstIndex { time < $0 } ?? images.count - 1]
        }
    }

    static let shared = SpotSkinStickerFrames()
    private static let most = SpotTokens.skinStickersKept
    private nonisolated static let mostFrames = SpotTokens.skinStickerFrames
    private nonisolated static let side = SpotTokens.skinStickerSide
    private nonisolated static let leastDelay = MotionTokens.skinStickerLeastDelay
    private nonisolated static let standardDelay = MotionTokens.skinStickerDelay

    private var kept: [URL: Frames] = [:]
    @ObservationIgnored private var order: [URL] = []
    @ObservationIgnored private var loads: Set<URL> = []

    func frames(of picture: URL) -> Frames? {
        kept[picture]
    }

    func load(_ picture: URL) async {
        guard kept[picture] == nil, !loads.contains(picture) else { return }
        loads.insert(picture)
        let frames = await Task.detached(priority: .userInitiated) { Self.read(picture) }.value
        loads.remove(picture)
        guard let frames else { return }
        kept[picture] = frames
        order = [picture] + order.filter { $0 != picture }
        for gone in order.dropFirst(Self.most) { kept[gone] = nil }
        order = Array(order.prefix(Self.most))
    }

    private nonisolated static func read(_ picture: URL) -> Frames? {
        guard let source = CGImageSourceCreateWithURL(picture as CFURL, nil) else { return nil }
        let count = min(CGImageSourceGetCount(source), mostFrames)
        let options = [kCGImageSourceCreateThumbnailFromImageAlways: true, kCGImageSourceThumbnailMaxPixelSize: side, kCGImageSourceCreateThumbnailWithTransform: true] as CFDictionary
        var images: [CGImage] = []
        var ends: [Double] = []
        var time = 0.0
        for index in 0..<count {
            autoreleasepool {
                guard let image = CGImageSourceCreateThumbnailAtIndex(source, index, options) else { return }
                images.append(image)
                time += delay(of: source, at: index)
                ends.append(time)
            }
        }
        guard !images.isEmpty else { return nil }
        return Frames(images: images, ends: ends, step: max(leastDelay, (ends.last ?? 0) / Double(images.count)))
    }

    private nonisolated static func delay(of source: CGImageSource, at index: Int) -> Double {
        let properties = CGImageSourceCopyPropertiesAtIndex(source, index, nil) as? [CFString: Any]
        let gif = properties?[kCGImagePropertyGIFDictionary] as? [CFString: Any]
        let png = properties?[kCGImagePropertyPNGDictionary] as? [CFString: Any]
        let delay = (gif?[kCGImagePropertyGIFUnclampedDelayTime] ?? gif?[kCGImagePropertyGIFDelayTime] ?? png?[kCGImagePropertyAPNGUnclampedDelayTime] ?? png?[kCGImagePropertyAPNGDelayTime]) as? Double
        return max(delay ?? standardDelay, leastDelay)
    }
}
