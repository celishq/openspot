import OpenspotCore
import SwiftUI

struct SpotFrost<Edge: Shape>: ViewModifier {
    let look: SpotGlassLook?
    let shape: Edge

    func body(content: Content) -> some View {
        content.background {
            shape
                .fill(look.map { AnyShapeStyle($0.frost) } ?? AnyShapeStyle(.clear))
                .overlay { shape.fill(look?.tint ?? .clear) }
                .overlay { shape.stroke(look == nil ? .clear : SpotTheme.pictureRim, lineWidth: SpotTokens.pictureRimLine) }
        }
    }
}
