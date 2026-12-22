import OpenspotCore
import SwiftUI

struct TimelineRecordRow: View {
    let record: TimelineRecord
    let look: TimelineSpotLook?

    var body: some View {
        HStack(spacing: SpotTokens.timelineGap) {
            picture
            VStack(alignment: .leading, spacing: SpotType.lineGap) {
                Text(record.text.split(separator: "\n").first.map(String.init) ?? record.text)
                    .lineLimit(1)
                Text("\(record.at, format: .dateTime.hour().minute()) · \(record.at, format: .dateTime.day().month(.abbreviated))")
                    .font(SpotType.detail)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
    }

    @ViewBuilder
    private var picture: some View {
        if case .image(let file) = record.kind {
            TimelineImage(path: file.path) { image in
                image.resizable().scaledToFill()
            } missing: {
                SpotNativeIcon(path: file.path, size: SpotTokens.timelineRowPicture)
            }
            .frame(width: SpotTokens.timelineRowPicture, height: SpotTokens.timelineRowPicture)
            .clipShape(SpotRoundShape(radius: SpotTokens.timelineThumbRadius))
            .overlay { SpotRoundShape(radius: SpotTokens.timelineThumbRadius).strokeBorder(SpotTheme.timelineCardRim) }
                .overlay(alignment: .bottomTrailing) {
                    TimelineAppIcon(record: record, look: look, side: SpotTokens.timelineRowBadge)
                        .offset(x: SpotTokens.timelineRowBadgeShift, y: SpotTokens.timelineRowBadgeShift)
                }
        } else {
            TimelineAppIcon(record: record, look: look, side: SpotTokens.timelineRowPicture)
        }
    }
}
