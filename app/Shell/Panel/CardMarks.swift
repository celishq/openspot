import OpenspotCore
import SwiftUI

struct CardMarks: View {
    let model: SpotsModel
    let entry: SpotsModel.Entry
    let size: SpotSize
    @Environment(\.spotIsShown) private var isShown

    var body: some View {
        ZStack {
            ZStack { SpotCardMark(model: model, entry: entry, size: size) }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
            if let stack = entry.face(on: size)?.stack, stack.hasPages {
                CardDots(model: model, spot: entry.id, count: stack.pages.count)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
            }
        }
        .modifier(SpotShownFade(isShown: isShown, hiddenScale: MotionTokens.hiddenScale))
    }
}
