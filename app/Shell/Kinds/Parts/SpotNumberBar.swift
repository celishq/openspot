import OpenspotCore
import SwiftUI

struct SpotNumberBar: View {
    let part: SpotPart
    let leastScale: CGFloat
    @Environment(\.spotIsOnSolid) private var isOnSolid

    var body: some View {
        ViewThatFits(in: .vertical) {
            if part.detail != nil {
                VStack(alignment: .leading, spacing: SpotType.lineGap) {
                    barLine
                    SpotNumberDetail(part: part)
                }
            }
            barLine
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .center)
    }

    private var barLine: some View {
        VStack(alignment: .leading, spacing: SpotType.barLineGap) {
            if part.title != nil || part.number?.text.isEmpty == false {
                HStack(alignment: .firstTextBaseline, spacing: SpotTokens.placeGap) {
                    SpotNumberTitle(part: part)
                    Spacer(minLength: 0)
                    SpotNumberText(part: part)
                        .font(SpotType.value)
                        .minimumScaleFactor(leastScale)
                }
            }
            line
        }
    }

    private var line: some View {
        let parts = SpotMeterPart.parts(of: part.number, colour: part.tint(onSolid: isOnSolid))
        return GeometryReader { room in
            ZStack(alignment: .leading) {
                Capsule().fill(SpotTheme.ink(onSolid: isOnSolid).opacity(SpotTheme.track))
                ForEach(parts.indices, id: \.self) { index in
                    let part = parts[index]
                    let gap = parts.count > 1 && index < parts.count - 1 ? SpotTokens.barPartGap : 0
                    Capsule().fill(part.colour)
                        .frame(width: Swift.max(0, room.size.width * (part.to - part.from) - gap))
                        .offset(x: room.size.width * part.from)
                }
            }
        }
        .frame(height: SpotTokens.metricBarLine)
    }
}
