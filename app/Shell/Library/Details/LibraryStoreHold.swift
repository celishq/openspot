import OpenspotCore
import SwiftUI

struct LibraryStoreHold: ViewModifier {
    let model: SpotsModel

    func body(content: Content) -> some View {
        content.spotShown(!model.isStoreHeld)
    }
}
