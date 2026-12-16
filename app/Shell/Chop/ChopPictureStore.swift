import AppKit
import OpenspotCore

@MainActor
final class ChopPictureStore {
    static let shared = ChopPictureStore()

    private final class Name: NSObject {
        let key: ChopPictureKey

        init(_ key: ChopPictureKey) {
            self.key = key
        }

        override var hash: Int {
            key.hashValue
        }

        override func isEqual(_ object: Any?) -> Bool {
            (object as? Name)?.key == key
        }
    }

    private final class Kept {
        let pictures: ChopPictures

        init(_ pictures: ChopPictures) {
            self.pictures = pictures
        }
    }

    private static let byteLimit = 16 << 20
    private let kept = NSCache<Name, Kept>()

    private init() {
        kept.totalCostLimit = Self.byteLimit
    }

    func cached(_ chop: Chop, withNormal: Bool) -> ChopPictures? {
        kept.object(forKey: Name(ChopPictureKey(chop, withNormal: withNormal)))?.pictures
    }

    func pictures(of chop: Chop, withNormal: Bool) async -> ChopPictures {
        if let kept = cached(chop, withNormal: withNormal) { return kept }
        let pictures = await chop.readPictures(withNormal: withNormal)
        kept.setObject(Kept(pictures), forKey: Name(ChopPictureKey(chop, withNormal: withNormal)), cost: pictures.bytes)
        return pictures
    }
}
