import AppKit
import OpenspotCore
import SwiftUI

@MainActor
final class HubIconPictures {
    static let shared = HubIconPictures()
    private static let limit = 8 << 20
    private static let pause = Duration.milliseconds(100)
    private static let space = CGColorSpace(name: CGColorSpace.displayP3) ?? CGColorSpaceCreateDeviceRGB()

    private var kept = TileCache<CGImage>(limit: limit, bytes: { $0.bytesPerRow * $0.height })
    private var palette: SpotPalette?
    private var isScrolling = false

    func picture(_ key: String) -> CGImage? {
        if palette !== SpotTheme.loaded {
            palette = SpotTheme.loaded
            kept.empty()
        }
        return kept[key]
    }

    func scrolls(_ next: Bool) {
        isScrolling = next
    }

    func still() async {
        while isScrolling, !Task.isCancelled { try? await Task.sleep(for: Self.pause) }
    }

    func draw(_ icon: some View, key: String, side: CGFloat, environment: EnvironmentValues) -> CGImage? {
        let loads = StillLoads()
        let renderer = ImageRenderer(content: icon
            .frame(width: side, height: side)
            .padding(SpotTokens.pageTileShade)
            .environment(\.self, environment)
            .environment(\.spotLoads, loads))
        let scale = environment.displayScale
        var image: CGImage?
        renderer.render(rasterizationScale: scale) { size, draw in
            guard let context = CGContext(data: nil, width: Int((size.width * scale).rounded(.up)), height: Int((size.height * scale).rounded(.up)), bitsPerComponent: 8, bytesPerRow: 0, space: Self.space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return }
            context.scaleBy(x: scale, y: scale)
            draw(context)
            image = context.makeImage()
        }
        guard let image, loads.isSettled else { return nil }
        kept.keep(image, of: key, sparing: [])
        return image
    }
}
