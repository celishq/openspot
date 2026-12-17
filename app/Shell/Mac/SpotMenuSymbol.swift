import AppKit
import SwiftUI

enum SpotMenuSymbol {
    @MainActor static func tinted(_ name: String, _ colour: Color) -> Image {
        let tint = NSImage.SymbolConfiguration(paletteColors: [NSColor(colour)])
        guard let symbol = NSImage(systemSymbolName: name, accessibilityDescription: nil)?.withSymbolConfiguration(tint) else { return Image(systemName: name) }
        symbol.isTemplate = false
        return Image(nsImage: symbol)
    }

    @MainActor static func upright(_ name: String, side: CGFloat) -> Image {
        guard let symbol = NSImage(systemSymbolName: name, accessibilityDescription: nil)?.withSymbolConfiguration(.init(scale: .large)) else { return Image(systemName: name) }
        let size = symbol.size
        let turned = NSImage(size: NSSize(width: side, height: side), flipped: false) { rect in
            let turn = NSAffineTransform()
            turn.translateX(by: rect.midX, yBy: rect.midY)
            turn.rotate(byDegrees: 90)
            turn.translateX(by: -size.width / 2, yBy: -size.height / 2)
            turn.concat()
            symbol.draw(in: NSRect(origin: .zero, size: size))
            return true
        }
        turned.isTemplate = true
        return Image(nsImage: turned)
    }
}
