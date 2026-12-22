import OpenspotCore
import SwiftUI

struct LookThemedThumb: View {
    let skin: Skin
    let colours: Theme.Appearance
    private let key: SkinAtlas.Key?
    @State private var picture: SpotSkinPicture?

    init(skin: Skin, colours: Theme.Appearance, isDark: Bool) {
        self.skin = skin
        self.colours = colours
        let key = skin.atlas(filling: (skin.colours.colour(.background, isDark: isDark) ?? colours.background).sample)
        self.key = key
        _picture = State(initialValue: key.flatMap { SpotSkinPictures.shared.cached($0) })
    }

    var body: some View {
        Group {
            if let picture, picture.key == key {
                LookSkinThumb(coat: SpotWornSkin(skin: skin, picture: picture), picture: picture, colours: colours)
            } else {
                colours.background.color
                    .aspectRatio(1, contentMode: .fit)
                    .clipShape(SpotRoundShape(radius: SpotTokens.pageLookThumbCorner))
            }
        }
        .task(id: key) {
            guard let key, picture?.key != key else { return }
            picture = await SpotSkinPictures.shared.picture(key)
        }
    }
}
