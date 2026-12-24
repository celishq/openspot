import OpenspotCore
import SwiftUI

struct SpotRowNumber: View {
    let number: NumberReading
    let color: PartColor?

    private var colour: Color {
        (color?.colour ?? SpotTheme.ink).color
    }

    var body: some View {
        if let countdown = number.countdown {
            SpotCountdown(countdown: countdown).font(SpotType.value).foregroundStyle(colour)
        } else if number.look == .ring, let fill = number.fill {
            ZStack {
                SpotRing(fill: fill, line: SpotTokens.lineRingLine, colour: colour)
                Text(number.bare)
                    .font(SpotType.controlValue)
                    .foregroundStyle(SpotTheme.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(SpotType.leastWordsScale)
                    .padding(SpotTokens.lineRingLine * 2)
            }
            .frame(width: SpotTokens.lineRingSide, height: SpotTokens.lineRingSide)
        } else if number.look == .series {
            SpotTrendBars(points: number.scaledPoints, colour: colour)
                .frame(width: SpotTokens.edgeMarkWidth, height: SpotTokens.lineTrendHeight)
        } else {
            Text(number.text)
                .font(SpotType.value)
                .foregroundStyle(colour)
                .lineLimit(1)
        }
    }
}
