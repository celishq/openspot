import OpenspotCore
import SwiftUI

struct LookThemedThumb: View {
    let skin: Skin
    let colours: Theme.Appearance
    let isDark: Bool
    @State private var picture: SpotSkinPicture?

    var body: some View {
        let key = skin.atlas(filling: (skin.colours.colour(.background, isDark: isDark) ?? colours.background).sample)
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
            guard let key else { return }
            picture = await SpotSkinPictures.shared.picture(key)
        }
    }
}
