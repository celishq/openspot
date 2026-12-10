import OpenspotCore
import SwiftUI

@MainActor
enum SymbolInk {
    private static var kept: [String: GlyphInk] = [:]
    private static let side = 64

    static func of(_ name: String) -> GlyphInk {
        if let ink = kept[name] { return ink }
        let ink = measure(name)
        if kept.count > 256 { kept.removeAll() }
        kept[name] = ink
        return ink
    }

    private static func measure(_ name: String) -> GlyphInk {
        let glyph = Image(systemName: name)
            .resizable()
            .scaledToFit()
            .symbolVariant(.fill)
            .fontWeight(SpotType.settingsTileWeight)
            .frame(width: CGFloat(side), height: CGFloat(side))
        let renderer = ImageRenderer(content: glyph)
        renderer.scale = 1
        var alpha = [UInt8](repeating: 0, count: side * side)
        if let image = renderer.cgImage {
            alpha.withUnsafeMutableBytes { bytes in
                let context = CGContext(data: bytes.baseAddress, width: side, height: side, bitsPerComponent: 8, bytesPerRow: side, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.alphaOnly.rawValue)
                context?.draw(image, in: CGRect(x: 0, y: 0, width: side, height: side))
            }
        }
        return GlyphInk(alpha: alpha, width: side, height: side)
    }
}
