import AppKit

struct ChopPictures: @unchecked Sendable {
    let shape: NSImage?
    let body: NSImage?
    let art: NSImage?
    let mask: NSImage?
    var normal: NSImage?

    var bytes: Int {
        [shape, body, art, mask, normal].compactMap { $0?.representations.first }.reduce(0) { $0 + max($1.pixelsWide, 0) * max($1.pixelsHigh, 0) * 4 }
    }
}
