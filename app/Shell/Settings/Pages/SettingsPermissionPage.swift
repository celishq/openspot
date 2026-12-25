import OpenspotCore
import SwiftUI

struct SettingsPermissionPage: SettingsPageView {
    let model: SpotsModel
    let access: AccessList.Entry

    var body: some View {
        let needers = access.spots.compactMap(book.spots.standing)
        let maybes = access.maybe.compactMap(book.spots.standing)
        return Group {
            title(.card, IconTile(access: access.id, side: SpotTokens.pageCompactTile), access.id.title, "\(access.id.purpose) \(access.status.sentence)") {
                if !access.isAllowed {
                    Button("Allow…") { act { await $0.allow(access: access.id) } }
                        .buttonStyle(.borderedProminent)
                }
            }
            if needers.isEmpty {
                empty("square.dashed", "No Spots Use This", "A spot that needs \(access.id.title) shows here once you add it.")
            } else {
                group("Spots Using This") {
                    lines(needers) { spotLine($0) }
                }
            }
            if !maybes.isEmpty {
                group("Spots That May Ask") {
                    lines(maybes) { spotLine($0) }
                }
            }
        }
    }

    private func spotLine(_ standing: SpotStanding) -> some View {
        row(open: .spotOf(standing.id)) {
            SpotIcon(spot: standing.spot, side: SpotTokens.pageRowTile)
            titled(standing.title, "")
            Spacer(minLength: SpotTokens.pageTrailingGap)
            SettingsSpotMark(readiness: standing.readiness)
            chevron
        }
    }
}
