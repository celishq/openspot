import SwiftUI

struct SpotSkinPhoto: View {
    let picture: SpotSkinPicture

    var body: some View {
        if let photo = picture.photo {
            Image(decorative: photo, scale: 1).resizable().interpolation(.high)
        }
    }
}
