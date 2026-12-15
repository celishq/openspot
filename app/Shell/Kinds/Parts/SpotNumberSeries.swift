import OpenspotCore
import SwiftUI

struct SpotNumberSeries: View {
    let part: SpotPart
    let leastScale: CGFloat
    @Environment(\.spotIsOnSolid) private var isOnSolid

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SpotNumberTitle(part: part)
            SpotNumberText(part: part)
                .font(SpotType.metric)
                .minimumScaleFactor(leastScale)
            SpotNumberDetail(part: part)
            SpotTrendBars(points: part.number?.scaledPoints ?? [], colour: part.tint(onSolid: isOnSolid).color)
                .padding(.top, SpotTokens.placeGap)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
}
