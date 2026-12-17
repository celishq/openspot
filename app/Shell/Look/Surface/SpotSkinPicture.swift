import OpenspotCore
import SwiftUI

struct SpotSkinPicture: Equatable, Sendable {
    let key: SkinAtlas.Key
    let facts: SkinAtlas.Facts
    let image: CGImage
    let photo: CGImage?

    init(key: SkinAtlas.Key, atlas: SkinAtlas) {
        self.key = key
        facts = atlas.facts
        image = atlas.image
        photo = atlas.image.cropping(to: CGRect(x: 0, y: 0, width: atlas.image.width, height: atlas.image.width))
    }

    static func == (lhs: Self, rhs: Self) -> Bool {
        lhs.key == rhs.key && lhs.image === rhs.image
    }

    var atlas: Image {
        Image(decorative: image, scale: 1)
    }
}
