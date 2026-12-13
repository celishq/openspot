import OpenspotCore
import SwiftUI

struct SpotEmptyField: ViewModifier {
    let model: SpotsModel
    let isHidden: Bool

    func body(content: Content) -> some View {
        content.spotShown(model.searchText.isEmpty && !isHidden && model.placeDemo?.query.isEmpty != false)
    }
}
