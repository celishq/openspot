import OpenspotCore
import SwiftUI

struct SpotPeekView: View {
    let model: SpotsModel
    let row: CGRect?

    var body: some View {
        if let rect = model.peekPane.rect, let source = row ?? model.peekPane.source {
            let isOpen = model.peekPane.isOpen
            let shape = SpotSurfaceShape(rect: isOpen ? rect : source, radius: SpotTokens.cardRadius)
            let morph = SheetMorph(card: source, sheet: rect)
            ZStack(alignment: .topLeading) {
                Color.clear
                    .spotGlass(in: shape)
                    .morph(isOpen ? 1 : 0, opacity: { 1 - SheetMorph.cardOpacity(at: $0) })
                if let peek = model.peekPane.peek {
                    PeekFace(model: model, peek: peek, pane: model.peekPane)
                        .frame(width: rect.width, height: rect.height)
                        .offset(x: rect.minX, y: rect.minY)
                        .morph(isOpen ? 1 : 0, offset: { [morph] in
                            let corner = morph.origin(at: $0)
                            return CGSize(width: corner.x - morph.sheet.minX, height: corner.y - morph.sheet.minY)
                        }, opacity: { SheetMorph.contentOpacity(at: $0, isOpen: isOpen) })
                        .clipShape(shape)
                }
            }
            .allowsHitTesting(false)
        }
    }
}
