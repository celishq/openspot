import OpenspotCore
import SwiftUI

struct PartRing: ViewModifier {
    let id: String
    let host: any NodeHost
    let ring: FocusRing
    let isShown: Bool

    func body(content: Content) -> some View {
        if isShown {
            content.overlay {
                Color.clear
                    .modifier(SpotSelectionRing(isSelected: host.selectedPart == id, shape: SpotRoundShape(ring.edge)))
                    .padding(.horizontal, -ring.outset.width)
                    .padding(.vertical, -ring.outset.height)
            }
        } else {
            content
        }
    }
}
