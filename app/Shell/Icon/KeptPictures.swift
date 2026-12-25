import AppKit
import OpenspotCore
import SwiftUI

@MainActor
final class KeptPictures {
    struct Key: Hashable {
        let subject: AnyHashable
        let side: CGFloat
        let theme: ObjectIdentifier
        let scheme: ColorScheme
        let contrast: ColorSchemeContrast
        let scale: CGFloat
    }

    static let shared = KeptPictures()
    private static let limit = 8 << 20
    private static let space = CGColorSpace(name: CGColorSpace.displayP3) ?? CGColorSpaceCreateDeviceRGB()

    private var kept = SizedCache<Key, CGImage>(limit: limit, bytes: { $0.bytesPerRow * $0.height })

    func picture(_ key: Key) -> CGImage? {
        kept[key]
    }

    func draw(_ icon: some View, key: Key, environment: EnvironmentValues) -> CGImage? {
        let loads = StillLoads()
        let renderer = ImageRenderer(content: icon
            .frame(width: key.side, height: key.side)
            .padding(SpotTokens.pageTileShadowReach)
            .environment(\.self, environment)
            .environment(\.spotLoads, loads))
        let scale = key.scale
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
