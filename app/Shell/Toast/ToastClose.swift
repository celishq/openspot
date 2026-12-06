import OpenspotCore
import SwiftUI

struct ToastClose: View {
    let toasts: Toasts
    let id: ToastID
    let edge: SurfaceEdge

    var body: some View {
        let isHovered = toasts.isHovered
        SpotCornerButton(symbol: "xmark", label: "Close", corner: .leading, edge: edge) {
            toasts.dismiss(id)
        }
        .spotShown(isHovered)
        .animation(SpotMotion.fade(isShown: isHovered), value: isHovered)
        .allowsHitTesting(isHovered)
    }
}
