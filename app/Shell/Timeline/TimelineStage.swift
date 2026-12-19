import OpenspotCore
import SwiftUI

struct TimelineStage: View {
    let reel: TimelineReel
    let value: String?
    let isShown: Bool
    let act: (TimelineAct) -> Void

    var body: some View {
        ZStack {
            SpotTheme.timelineStage
            ZStack {
                if reel.chosen.count > 1 {
                    TimelineFan(records: reel.chosen, looks: reel.looks)
                } else if let record = reel.selected {
                    TimelineMoment(record: record, look: reel.looks[record.spot], value: value ?? record.text, behind: reel.behind.count)
                } else {
                    Text("Nothing matches.")
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.top, SpotTokens.timelineStageTop)
            .padding(.horizontal, SpotTokens.timelineStageSide)
            .padding(.bottom, SpotTokens.timelineStageFoot)
            VStack {
                Spacer()
                HStack(spacing: SpotTokens.timelineFootGap) {
                    Button { act(.copy) } label: { KeyLabel(title: reel.chosen.count > 1 ? "Copy \(reel.chosen.count)" : "Copy", key: "↩") }
                        .buttonStyle(.dialogMain)
                        .frame(width: SpotTokens.timelineButtonWidth)
                    if reel.chosen.count == 1, reel.selected?.kind == .secret {
                        Button(isShown ? "Hide" : "Show") { act(.show) }
                            .buttonStyle(DialogButtonStyle())
                            .frame(width: SpotTokens.timelineButtonWidth)
                    }
                }
                .controlSize(.large)
                .disabled(reel.selected == nil)
                .frame(height: SpotTokens.timelineFootHeight)
            }
        }
    }
}
