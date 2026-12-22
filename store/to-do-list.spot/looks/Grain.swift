import SwiftUI

/// The grain of paper: one small picture, drawn once and tiled.
struct Grain: View {
    let strength: Double

    private static let tile: CGImage? = {
        let side = 128
        var chance = Chance(42)
        var bytes = [UInt8](repeating: 0, count: side * side)
        for index in bytes.indices { bytes[index] = UInt8.random(in: 90...255, using: &chance) }
        for _ in 0..<70 {
            var x = Int.random(in: 0..<side, using: &chance), y = Int.random(in: 0..<side, using: &chance)
            for _ in 0..<Int.random(in: 6...20, using: &chance) {
                bytes[y * side + x] = 40
                x = (x + 1) % side
                y = (y + Int.random(in: -1...1, using: &chance) + side) % side
            }
        }
        guard let data = CGDataProvider(data: Data(bytes) as CFData) else { return nil }
        return CGImage(width: side, height: side, bitsPerComponent: 8, bitsPerPixel: 8, bytesPerRow: side, space: CGColorSpaceCreateDeviceGray(), bitmapInfo: [], provider: data, decode: nil, shouldInterpolate: false, intent: .defaultIntent)
    }()

    var body: some View {
        if let tile = Self.tile {
            Image(decorative: tile, scale: 2).resizable(resizingMode: .tile).opacity(strength).blendMode(.multiply)
        }
    }
}
