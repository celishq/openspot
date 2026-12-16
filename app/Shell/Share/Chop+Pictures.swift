import AppKit
import OpenspotCore

extension Chop {
    @concurrent
    func readPictures(withNormal: Bool = false) async -> ChopPictures {
        var layers = files.compactMapValues { NSImage(contentsOfFile: $0.path) }
        if layers[.relief] == nil { layers[.relief] = symbolPicture() }
        return ChopPictures(layers: layers, normal: withNormal ? layers[.relief].flatMap(normalPicture) : nil)
    }

    private func normalPicture(of relief: NSImage) -> NSImage? {
        if reliefIsNormal { return relief }
        guard let map = relief.cgImage(forProposedRect: nil, context: nil, hints: nil).flatMap(normalMap) else { return nil }
        return NSImage(cgImage: map, size: NSSize(width: map.width, height: map.height))
    }

    private func symbolPicture() -> NSImage? {
        let side = SpotTokens.chopSymbolCanvas
        let room = side * SpotTokens.chopSymbolShare
        guard files[.relief] == nil, let mark = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?.withSymbolConfiguration(.init(pointSize: room, weight: .bold)) else { return nil }
        let scale = min(room / mark.size.width, room / mark.size.height)
        let size = NSSize(width: mark.size.width * scale, height: mark.size.height * scale)
        guard let canvas = CGContext(
            data: nil, width: Int(side * SpotTokens.pictureScale), height: Int(side * SpotTokens.pictureScale), bitsPerComponent: 8, bytesPerRow: 0,
            space: CGColorSpaceCreateDeviceRGB(), bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ) else { return nil }
        canvas.scaleBy(x: SpotTokens.pictureScale, y: SpotTokens.pictureScale)
        NSGraphicsContext.saveGraphicsState()
        NSGraphicsContext.current = NSGraphicsContext(cgContext: canvas, flipped: false)
        mark.draw(in: NSRect(x: (side - size.width) / 2, y: (side - size.height) / 2, width: size.width, height: size.height))
        NSGraphicsContext.restoreGraphicsState()
        return canvas.makeImage().map { NSImage(cgImage: $0, size: NSSize(width: side, height: side)) }
    }
}
