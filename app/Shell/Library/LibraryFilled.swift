import OpenspotCore
import SwiftUI

struct LibraryFilled<Content: View>: View {
    let model: SpotsModel
    let content: Content

    var body: some View {
        let fill = model.library.fill
        if fill == .light {
            Color.clear
        } else {
            content.spotShown(fill == .shown)
        }
    }
}
