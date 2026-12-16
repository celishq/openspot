import AppKit
import OpenspotCore

extension Chop {
    @concurrent
    func readPictures() async -> ChopPictures {
        let picture = { (path: String?) in path.flatMap { NSImage(contentsOfFile: $0) } }
        return ChopPictures(shape: picture(shape), body: picture(body), art: picture(art) ?? symbolPicture(), mask: picture(mask))
    }

    private func symbolPicture() -> NSImage? {
        let side = SpotTokens.chopSymbolCanvas
        let room = side * SpotTokens.chopSymbolShare
        guard art == nil, let mark = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?.withSymbolConfiguration(.init(pointSize: room, weight: .bold)) else { return nil }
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
