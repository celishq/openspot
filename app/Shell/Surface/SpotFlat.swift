import OpenspotCore
import SwiftUI

struct SpotFlat: ViewModifier {
    let shape: SpotRoundShape
    let isSolid: Bool

    func body(content: Content) -> some View {
        content
            .background { if isSolid { shape.fill(SpotTheme.solid) } }
            .overlay { shape.stroke(isSolid ? .clear : SpotTheme.pictureRim, lineWidth: SpotTokens.pictureRimLine) }
    }
}
