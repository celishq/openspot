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
        return NSImage(size: NSSize(width: side, height: side), flipped: false) { rect in
            mark.draw(in: NSRect(x: rect.midX - size.width / 2, y: rect.midY - size.height / 2, width: size.width, height: size.height))
            return true
        }
    }
}
