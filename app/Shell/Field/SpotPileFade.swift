import OpenspotCore
import SwiftUI

struct SpotPileFade: ViewModifier {
    let model: SpotsModel
    let isOn: Bool
    let width: CGFloat
    let pileLeft: CGFloat

    func body(content: Content) -> some View {
        content.mask { mask }
    }

    private var mask: some View {
        ZStack {
            LinearGradient(stops: [
                .init(color: SpotTheme.mask, location: (pileLeft - SpotTokens.attachmentGap) / width),
                .init(color: .clear, location: pileLeft / width),
            ], startPoint: .leading, endPoint: .trailing)
            SpotTheme.mask
                .animation(model.isShown ? SpotMotion.fade(isShown: true) : nil) {
                    $0.spotShown(model.attachments.isHidden)
                }
            SpotTheme.mask
                .padding(.horizontal, -SpotTokens.fieldCaretRoom)
                .spotShown(!isOn)
        }
    }
}
