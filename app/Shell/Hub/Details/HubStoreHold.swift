import OpenspotCore
import SwiftUI

struct HubStoreHold: ViewModifier {
    let model: SpotsModel

    func body(content: Content) -> some View {
        content.spotShown(!model.isStoreHeld)
    }
}
