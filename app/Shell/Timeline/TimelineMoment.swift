import OpenspotCore
import SwiftUI

struct TimelineMoment: View {
    let record: TimelineRecord
    let look: TimelineSpotLook?
    let value: String
    let behind: Int

    var body: some View {
        TimelineImage(path: record.picture) { picture in
            VStack(spacing: SpotTokens.padding) {
                picture
                    .resizable()
                    .scaledToFit()
                    .clipShape(SpotRoundShape(radius: SpotTokens.timelineMomentRadius))
                    .background { depth }
                    .shadow(color: SpotTheme.timelineCardShade, radius: SpotTokens.timelineShade, y: SpotTokens.timelineDrop)
                HStack(spacing: SpotTokens.timelineGap) {
                    TimelineAppIcon(record: record, look: look, side: SpotTokens.timelineRowIcon)
                    Text(value)
                        .font(SpotType.strong)
                        .lineLimit(1)
                    Text("\(record.app == record.spot ? look?.name ?? record.spot : record.app) · \(record.at.formatted(.dateTime.weekday(.wide).hour().minute()))")
                        .font(SpotType.detail)
                        .foregroundStyle(.secondary)
                }
            }
        } missing: {
            TimelineCard(record: record, look: look, value: value)
                .background { depth }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private var depth: some View {
        ZStack {
            ForEach((1...max(behind, 1)).reversed(), id: \.self) { level in
                SpotRoundShape(radius: SpotTokens.timelineMomentRadius)
                    .fill(SpotTheme.timelinePage)
                    .overlay { SpotRoundShape(radius: SpotTokens.timelineMomentRadius).strokeBorder(SpotTheme.timelineCardRim) }
                    .scaleEffect(1 - SpotTokens.timelineBehindShrink * Double(level), anchor: .bottom)
                    .offset(y: SpotTokens.timelineBehindRise * Double(level))
                    .opacity(behind == 0 ? 0 : 1 - SpotTokens.timelineBehindFade * Double(level))
            }
        }
    }
}
