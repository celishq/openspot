import OpenspotCore
import SwiftUI

struct CardDots: View {
    let model: SpotsModel
    let entry: SpotsModel.Entry
    let size: SpotSize
    @Environment(\.spotIsShown) private var isShown

    var body: some View {
        if let count = pageCount {
            dots(count)
                .offset(y: SpotTokens.stackDots + SpotTokens.stackDotsGap)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
                .modifier(SpotShownFade(isShown: isShown, hiddenScale: MotionTokens.hiddenScale))
        }
    }

    private var pageCount: Int? {
        guard entry.item == nil || entry.item?.card != nil, entry.state.face.draws(on: size),
              let count = entry.state.face.stack?.pages.count, count > 1 else { return nil }
        return count
    }

    private func dots(_ count: Int) -> some View {
        let index = model.runsByID[entry.id]?.stackPage ?? 0
        return HStack(spacing: 0) {
            ForEach(0..<count, id: \.self) { place in
                Button { model.turnPage(to: place, of: entry.id) } label: {
                    Circle()
                        .fill(SpotTheme.ink.opacity(place == index ? 1 : SpotTheme.stackDotDim))
                        .frame(width: SpotTokens.stackDot, height: SpotTokens.stackDot)
                        .frame(width: SpotTokens.stackDots, height: SpotTokens.stackDots)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel("Page \(place + 1) of \(count)")
                .accessibilityAddTraits(place == index ? .isSelected : [])
            }
        }
    }
}
