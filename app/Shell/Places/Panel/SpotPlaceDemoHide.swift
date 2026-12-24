import OpenspotCore
import SwiftUI

struct SpotPlaceDemoHide: ViewModifier {
    let model: SpotsModel

    func body(content: Content) -> some View {
        content.spotShown(model.placeDemo?.placements.isEmpty != false)
    }
}
