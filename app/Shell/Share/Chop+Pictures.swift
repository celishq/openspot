import AppKit
import OpenspotCore

extension Chop {
    @concurrent
    func readPictures(withNormal: Bool = false) async -> ChopPictures {
        let picture = { (path: String?) in path.flatMap { NSImage(contentsOfFile: $0) } }
        let art = picture(art) ?? symbolPicture()
        return ChopPictures(shape: picture(shape), body: picture(body), art: art, mask: picture(mask), normal: withNormal ? art.flatMap(normalPicture) : nil)
    }

    private func normalPicture(of art: NSImage) -> NSImage? {
        if artIsNormal { return art }
        guard let map = art.cgImage(forProposedRect: nil, context: nil, hints: nil).flatMap(normalMap) else { return nil }
        return NSImage(cgImage: map, size: NSSize(width: map.width, height: map.height))
    }

    private func symbolPicture() -> NSImage? {
        let side = SpotTokens.chopSymbolCanvas
        let room = side * SpotTokens.chopSymbolShare
        guard art == nil, let mark = NSImage(systemSymbolName: symbol, accessibilityDescription: nil)?.withSymbolConfiguration(.init(pointSize: room, weight: .bold)) else { return nil }
        let scale = min(room / mark.size.width, room / mark.size.height)
        let size = NSSize(width: mark.size.width * scale, height: mark.size.height * scale)
        return NSImage(size: NSSize(width: side, height: side), flipped: false) { rect in
            mark.draw(in: NSRect(x: rect.midX - size.width / 2, y: rect.midY - size.height / 2, width: size.width, height: size.height))
            return true
        }
    }
}
