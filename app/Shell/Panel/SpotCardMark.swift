import OpenspotCore
import SwiftUI

struct SpotCardMark: View {
    let model: SpotsModel
    let entry: SpotsModel.Entry
    let size: SpotSize
    @Environment(\.spotIsShown) private var isShown

    var body: some View {
        ZStack(alignment: .topTrailing) { mark }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topTrailing)
            .modifier(SpotShownFade(isShown: isShown, hiddenScale: MotionTokens.hiddenScale))
    }

    @ViewBuilder
    private var mark: some View {
        switch model.cornerMark(of: entry) {
        case .failed(let failure):
            SpotCornerMark(label: .symbol("exclamationmark.triangle.fill"), size: size)
                .accessibilityLabel("Last run failed")
                .accessibilityAddTraits(.isButton)
                .modifier(SpotFailureTip(model: model, id: entry.id, text: failure))
                .onTapGesture { model.run(.failures(entry.spot.id)) }
        case .locked:
            SpotCornerMark(label: .symbol("lock.fill"), size: size)
                .transition(.opacity)
                .allowsHitTesting(false)
                .accessibilityLabel(SpotReadiness.access.word)
        case .new:
            SpotCornerMark(label: .word("New"), size: size)
                .transition(.opacity)
                .allowsHitTesting(false)
                .accessibilityLabel("New")
        case nil:
            EmptyView()
        }
    }
}
