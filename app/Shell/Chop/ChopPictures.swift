import AppKit
import OpenspotCore

struct ChopPictures: @unchecked Sendable {
    let layers: [ChopLayer: NSImage]
    var normal: NSImage?

    var bytes: Int {
        (layers.values + [normal].compactMap(\.self)).compactMap(\.representations.first).reduce(0) { $0 + max($1.pixelsWide, 0) * max($1.pixelsHigh, 0) * 4 }
    }
}
