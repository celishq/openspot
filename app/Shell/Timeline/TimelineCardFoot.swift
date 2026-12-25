import OpenspotCore
import SwiftUI

struct TimelineCardFoot: View {
    let record: TimelineRecord
    let look: TimelineSpotLook?
    let what: String

    var body: some View {
        HStack(spacing: SpotTokens.timelineGap) {
            TimelineAppIcon(record: record, look: look, side: SpotTokens.timelineFootIcon)
            Text(record.app == record.spot ? look?.name ?? record.spot : record.app)
                .font(SpotType.detail.weight(.semibold))
            Text(record.at, format: .dateTime.weekday(.abbreviated).hour().minute())
                .font(SpotType.detail)
                .foregroundStyle(.secondary)
            Spacer(minLength: SpotTokens.timelineGap)
            switch record.kind {
            case .failure:
                Text("Failure")
                    .font(SpotType.detail)
                    .foregroundStyle(SpotTheme.timelineFailure)
            case .secret:
                Text(record.until.map { "Secret · deleted at \($0, format: .dateTime.hour().minute())" } ?? "Secret")
                    .font(SpotType.detail)
                    .foregroundStyle(SpotTheme.timelineSecret)
            default:
                Text(what)
                    .font(SpotType.detail)
                    .foregroundStyle(.tertiary)
            }
        }
        .lineLimit(1)
        .padding(SpotTokens.timelineFootPadding)
    }
}
