import Foundation

public struct ThemeLevel: Equatable, Sendable {
    static let surfaceSection = "surface"
    static let stickersKey = "stickers"

    var picture: URL?
    var isBare = false
    var material: Skin.Material?
    var lay: Skin.Lay?
    var numbers: [Skin.Number: Double] = [:]
    var stickers: [SkinSticker]?
    var colours = SkinColours()

    var hasOwnPicture: Bool {
        picture != nil || isBare
    }

    var isEmpty: Bool {
        self == ThemeLevel()
    }

    init() {}

    init(_ skin: Skin, over base: Skin) {
        if skin.picture != base.picture || skin.isBare != base.isBare {
            picture = skin.picture
            isBare = skin.picture == nil
        }
        let below = hasOwnPicture ? base.withoutSurface : base
        if hasOwnPicture || skin.material != below.material { material = skin.material }
        if skin.lay != below.lay { lay = skin.lay }
        for number in Skin.Number.allCases {
            let isKept = hasOwnPicture ? skin.numbers[number] != nil : skin[number] != below[number]
            if isKept { numbers[number] = skin[number] }
        }
        if skin.stickers != base.stickers { stickers = skin.stickers }
        colours = skin.colours.differing(from: base.colours)
    }

    func over(_ base: Skin) -> Skin {
        var next = hasOwnPicture ? base.withoutSurface : base
        if hasOwnPicture { next.put(picture, isBare: isBare) }
        if let material { next.material = material }
        if let lay { next.lay = lay }
        for (number, value) in numbers { next[number] = value }
        if let stickers { next.stickers = stickers }
        next.colours = colours.over(base.colours)
        return next
    }
}
