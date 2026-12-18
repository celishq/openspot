import AppKit
import OpenspotCore

@MainActor
final class SpotPeekThumbnails {
    static let shared = SpotPeekThumbnails()

    private static let byteLimit = 16 << 20

    private let images = PictureCache(byteLimit: SpotPeekThumbnails.byteLimit)

    private init() {}

    func cached(_ path: String) -> NSImage? {
        images.cached(path)
    }

    func image(_ path: String, scale: CGFloat) async -> NSImage? {
        let side = SpotTokens.peekWidth
        return await images.value(path, cost: { Int($0.size.width * $0.size.height * scale * scale) * 4 }) {
            Task { await FileThumbnail(path: path).image(side: side, scale: scale) }
        }
    }
}
