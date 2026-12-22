import SwiftUI

/// What lies under the words of a sheet, with its shadow.
struct Material: View {
    let look: Look
    let dark: Bool

    var body: some View {
        switch look {
        case .sticker: sticker
        case .openspot:
            Color.clear.glassEffect(.regular.tint(dark ? Color.black.opacity(0.35) : Color.white.opacity(0.3)), in: .rect(cornerRadius: 26, style: .continuous))
        case .macos:
            RoundedRectangle(cornerRadius: 22, style: .continuous).fill(dark ? Color(white: 0.12) : .white)
                .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).strokeBorder(dark ? Color.white.opacity(0.12) : Color.black.opacity(0.05), lineWidth: 0.5))
                .shadow(color: .black.opacity(0.18), radius: 8, y: 3)
        case .calendar: calendar
        }
    }

    private var sticker: some View {
        ZStack {
            Rectangle().fill(.black.opacity(0.45)).padding(.top, 60).padding(.horizontal, 8).rotationEffect(.degrees(1.6), anchor: .topLeading).offset(y: 5).blur(radius: 9)
            Bent().fill(LinearGradient(stops: [
                .init(color: Color(red: 0.95, green: 0.82, blue: 0.36), location: 0),
                .init(color: Color(red: 1, green: 0.89, blue: 0.47), location: 0.13),
                .init(color: Color(red: 1, green: 0.9, blue: 0.5), location: 0.7),
                .init(color: Color(red: 1, green: 0.94, blue: 0.63), location: 0.94),
                .init(color: Color(red: 0.96, green: 0.85, blue: 0.46), location: 1)
            ], startPoint: .top, endPoint: .bottom))
            Grain(strength: 0.05).clipShape(Bent())
        }
        .shadow(color: .black.opacity(0.18), radius: 1.5, y: 1)
    }

    private var calendar: some View {
        ZStack {
            ForEach([3, 2, 1], id: \.self) { leaf in
                RoundedRectangle(cornerRadius: 5).fill(Color(white: 0.97 - Double(leaf) * 0.05)).offset(y: CGFloat(leaf) * 2.5).padding(.horizontal, CGFloat(leaf) * 1.2)
            }
            .shadow(color: .black.opacity(0.1), radius: 1, y: 1)
            RoundedRectangle(cornerRadius: 5).fill(Color(red: 0.995, green: 0.99, blue: 0.975))
            Grain(strength: 0.05).clipShape(RoundedRectangle(cornerRadius: 5))
        }
        .compositingGroup()
        .shadow(color: .black.opacity(0.3), radius: 12, y: 8)
    }
}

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
