import OpenspotCore
import SwiftUI

struct ManageCardLight: ViewModifier {
    let light: ManageLight
    let id: String
    let size: SpotSize
    let isOn: Bool

    func body(content: Content) -> some View {
        content.modifier(SpotSelectionRing(isSelected: isOn && light.spot == id, shape: SpotRoundShape(SurfaceEdge(card: size))))
    }
}
