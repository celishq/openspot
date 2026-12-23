import AppKit

/// The confetti of one look: its colours, and whether it is cut from paper or from polished foil, as in the spot Confetti.
struct Scraps {
    let colors: [Int]
    let finish: Finish

    enum Finish { case paper, foil }

    /// The shapes, each as often as it falls.
    private static let sizes = [CGSize](repeating: CGSize(width: 16, height: 9), count: 5) + [CGSize](repeating: CGSize(width: 11, height: 11), count: 3) + [CGSize(width: 22, height: 5)]
    private static let steps = 12

    /// The pictures of each shape in each colour, one for each step of a full turn.
    func turns(scale: CGFloat) -> [[CGImage]] {
        colors.flatMap { hex in
            let color = NSColor(srgbRed: CGFloat(hex >> 16 & 0xFF) / 255, green: CGFloat(hex >> 8 & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
            return Self.sizes.map { size in (0..<Self.steps).compactMap { picture(size, color, turn: Double($0) / Double(Self.steps) * 2 * .pi, scale: scale) } }
        }
    }

    private func picture(_ size: CGSize, _ color: NSColor, turn: Double, scale: CGFloat) -> CGImage? {
        let space = CGColorSpace(name: CGColorSpace.sRGB)!, stops = light(at: turn)
        guard let canvas = CGContext(data: nil, width: Int(size.width * scale), height: Int(size.height * scale), bitsPerComponent: 8, bytesPerRow: 0, space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue),
              let gradient = CGGradient(colorsSpace: space, colors: stops.map { Self.shade(color, $0.light) } as CFArray, locations: stops.map(\.place)) else { return nil }
        canvas.scaleBy(x: scale, y: scale)
        canvas.drawLinearGradient(gradient, start: .zero, end: CGPoint(x: size.width, y: size.height), options: [.drawsBeforeStartLocation, .drawsAfterEndLocation])
        return canvas.makeImage()
    }

    /// The light over a piece from corner to corner: soft on paper, and on foil a glint that runs across as it turns.
    private func light(at turn: Double) -> [(place: CGFloat, light: CGFloat)] {
        switch finish {
        case .paper:
            let dim = 0.1 * (cos(turn) - 1)
            return [(0, dim - 0.14), (0.45, dim), (1, dim + 0.28)]
        case .foil:
            let at = turn / (2 * .pi), glint = pow(max(0, cos(turn - 0.6)), 8)
            return [(0, -0.5), (max(0.01, at - 0.26), -0.1), (max(0.02, min(0.98, at)), 0.6 + 0.38 * glint), (min(0.99, at + 0.26), -0.06), (1, -0.48)]
        }
    }

    /// The colour mixed toward white, or toward a deeper tone of itself below 0.
    private static func shade(_ color: NSColor, _ light: CGFloat) -> CGColor {
        guard light < 0 else { return (color.blended(withFraction: light, of: .white) ?? color).cgColor }
        return NSColor(hue: color.hueComponent, saturation: min(1, color.saturationComponent * (1 - 0.25 * light)), brightness: color.brightnessComponent * (1 + 0.8 * light), alpha: 1).cgColor
    }
}
