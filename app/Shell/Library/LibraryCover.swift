import OpenspotCore
import SwiftUI

struct LibraryCover<Value: Equatable, Content: View>: View {
    let shown: Value?
    let area: CGRect
    @ViewBuilder let content: (Value) -> Content

    var body: some View {
        ZStack {
            if let shown {
                SpotRoundShape(SurfaceEdge.window.inner(by: SpotTokens.libraryRowPadding))
                    .fill(.regularMaterial)
                    .overlay { content(shown) }
                    .transition(.opacity)
            }
        }
        .frame(width: area.width, height: area.height)
        .offset(x: area.minX, y: area.minY)
        .animation(SpotMotion.fade(isShown: shown != nil), value: shown)
        .allowsHitTesting(false)
    }
}
