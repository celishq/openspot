import OpenspotCore
import SwiftUI

struct TimelineFan: View {
    let records: [TimelineRecord]
    let looks: [String: TimelineSpotLook]

    var body: some View {
        let shown = Array(records.prefix(SpotTokens.timelineFanLimit).enumerated())
        ZStack {
            ForEach(shown.reversed(), id: \.element.id) { place, record in
                TimelineCard(record: record, look: looks[record.spot], value: record.text, isCompact: true)
                    .overlay(alignment: .topTrailing) { if place == 0 { TimelineCount(count: records.count) } }
                    .rotationEffect(.degrees(SpotTokens.timelineFanTurns[place]))
                    .offset(x: SpotTokens.timelineFanShifts[place].width, y: SpotTokens.timelineFanShifts[place].height)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }
}
