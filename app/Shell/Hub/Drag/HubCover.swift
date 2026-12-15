import OpenspotCore
import SwiftUI

struct HubCover<Value: Equatable, Content: View>: View {
    let shown: Value?
    let area: CGRect
    var isLit = false
    @ViewBuilder let content: (Value) -> Content

    var body: some View {
        ZStack {
            if let shown {
                content(shown)
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .spotGlass(isLit ? .regular.tint(SpotTheme.settingsSelection) : .regular, in: SpotRoundShape(SurfaceEdge.window.inner(by: SpotTokens.hubSidebarInset)))
                    .transition(.opacity)
            }
        }
        .frame(width: area.width, height: area.height)
        .offset(x: area.minX, y: area.minY)
        .allowsHitTesting(false)
    }
}
