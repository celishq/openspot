import OpenspotCore
import SwiftUI

struct FloatMenuView: View {
    let model: SpotsModel
    let onPlace: (CGRect) -> Void

    var body: some View {
        if let menu = model.menu, case .float = model.menuHome, let frame = model.menuFrame {
            let outline = SpotRoundShape(radius: SpotActionMenuView.radius)
            SpotActionMenuView(of: model, menu: menu, frame: frame)
                .equatable()
                .spotGlass(in: outline)
                .environment(\.spotIsShown, true)
                .onChange(of: frame.rect(of: menu), initial: true) { _, place in onPlace(place) }
        }
    }
}
