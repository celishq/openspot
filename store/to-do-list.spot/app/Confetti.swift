import AppKit
import QuartzCore

/// A burst of paper from a sheet whose list is done. It lies over the screen, takes no click, and goes when the last
/// piece has fallen.
@MainActor
enum Confetti {
    private static let colors: [NSColor] = [.systemRed, .systemOrange, .systemYellow, .systemGreen, .systemTeal, .systemBlue, .systemPurple, .systemPink]
    private static let fall: Double = 3.6

    static func burst(from paper: CGRect, on screen: NSScreen) {
        guard !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        let window = NSPanel(contentRect: screen.frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.ignoresMouseEvents = true
        window.isReleasedWhenClosed = false
        window.level = NSWindow.Level(rawValue: NSWindow.Level.floating.rawValue + 1)
        window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        let view = NSView(frame: CGRect(origin: .zero, size: screen.frame.size))
        view.wantsLayer = true
        window.contentView = view
        let area = paper.offsetBy(dx: -screen.frame.minX, dy: -screen.frame.minY)
        let sides = [(CGPoint(x: area.minX, y: area.minY + area.height * 0.35), Double.pi * 0.68), (CGPoint(x: area.maxX, y: area.minY + area.height * 0.35), Double.pi * 0.32)]
        let emitters = sides.map { emitter(at: $0, aim: $1, scale: screen.backingScaleFactor) }
        emitters.forEach { view.layer?.addSublayer($0) }
        window.orderFrontRegardless()
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.18) { emitters.forEach { $0.birthRate = 0 } }
        DispatchQueue.main.asyncAfter(deadline: .now() + fall + 0.3) { window.close() }
    }

    private static func emitter(at point: CGPoint, aim: Double, scale: CGFloat) -> CAEmitterLayer {
        let layer = CAEmitterLayer()
        layer.emitterPosition = point
        layer.emitterShape = .point
        layer.beginTime = CACurrentMediaTime()
        layer.emitterCells = colors.flatMap { color in
            Piece.allCases.map { piece in
                let cell = CAEmitterCell()
                cell.contents = piece.image(color, scale: scale)
                cell.contentsScale = scale
                cell.birthRate = 70
                cell.lifetime = Float(fall * 0.8)
                cell.lifetimeRange = Float(fall * 0.2)
                cell.velocity = 480
                cell.velocityRange = 300
                cell.emissionLongitude = aim
                cell.emissionRange = .pi / 3.5
                cell.yAcceleration = -520
                cell.spin = 3
                cell.spinRange = 9
                cell.scale = 0.9
                cell.scaleRange = 0.35
                cell.alphaSpeed = -0.28
                return cell
            }
        }
        return layer
    }

    private enum Piece: CaseIterable {
        case strip, dot

        func image(_ color: NSColor, scale: CGFloat) -> CGImage? {
            let size = self == .strip ? CGSize(width: 12, height: 7) : CGSize(width: 8, height: 8)
            guard let canvas = CGContext(data: nil, width: Int(size.width * scale), height: Int(size.height * scale), bitsPerComponent: 8, bytesPerRow: 0, space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
            canvas.scaleBy(x: scale, y: scale)
            canvas.setFillColor(color.cgColor)
            let box = CGRect(origin: .zero, size: size)
            if self == .strip { canvas.fill(box) } else { canvas.fillEllipse(in: box) }
            return canvas.makeImage()
        }
    }
}
