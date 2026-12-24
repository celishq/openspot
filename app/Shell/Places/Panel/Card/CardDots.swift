import OpenspotCore
import SwiftUI

struct CardDots: View {
    let model: SpotsModel
    let spot: String
    let count: Int

    var body: some View {
        let index = model.runsByID[spot]?.stackPage ?? 0
        HStack(spacing: 0) {
            ForEach(0..<count, id: \.self) { place in
                Button { model.turnPage(to: place, of: spot) } label: {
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
        .offset(y: SpotTokens.stackDots + SpotTokens.stackDotsGap)
    }
}
