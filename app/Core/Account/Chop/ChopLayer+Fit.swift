import Foundation

extension ChopLayer {
    static let side = 320
    static let limit = 125_000
    private static let sides = [side, 256, 200, 160, 128]

    static func fitted(_ picture: Data) -> Data? {
        sides.lazy.compactMap { PictureFormat.png(of: picture, side: $0) }.first { $0.count <= limit }
    }

    static func travelling(_ data: Data, named name: String) -> Data? {
        if data.count <= limit { return data }
        return name.hasSuffix(".\(PictureFormat.png.pathExtension)") ? fitted(data) : nil
    }
}
