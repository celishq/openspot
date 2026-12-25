import OpenspotCore
import SwiftUI

struct SettingsAttentionPage: SettingsPageView {
    let model: SpotsModel

    var body: some View {
        let waiting = book.spots.waiting
        return Group {
            title(of: .attention)
            if waiting.isEmpty {
                empty("checkmark.circle", "Nothing Needs You", "Each spot has the permissions and the settings it needs.")
            } else {
                group(waiting.count == 1 ? "1 spot needs you" : "\(waiting.count) spots need you") {
                    lines(waiting) { standing in
                        row(open: .spotOf(standing.id)) {
                            SpotIcon(spot: standing.spot, side: SpotTokens.pageRowTile)
                            titled(standing.title, standing.lack)
                            Spacer(minLength: SpotTokens.pageTrailingGap)
                            fix(standing)
                        }
                    }
                }
            }
        }
    }

    @ViewBuilder
    private func fix(_ standing: SpotStanding) -> some View {
        if let fix = standing.fix {
            Button(fix) { act { await $0.fix(standing) } }
        }
    }
}
