import OpenspotCore
import SwiftUI

struct SignedHistorySection: PageView {
    let history: SignedHistory
    @State private var showsMore = false
    @State private var showsKey = false

    var body: some View {
        bare {
            VStack(alignment: .leading, spacing: SpotTokens.pageHeroGap) {
                GroupHead(showsMore ? "Signed By" : "Last Signed By", line: showsMore ? "A handle is the signer's own word, and the key proves who signed." : nil) {} link: {
                    GroupLink(showsMore ? "Show Less" : "Show More") { showsMore.toggle() }
                }
                card
                    .padding(SpotTokens.chopGap)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(Color.primary.opacity(SpotTheme.settingsQuieterFill), in: SpotRoundShape(radius: SpotTokens.chopTileRadius))
                    .padding(.horizontal, -SpotTokens.pageTileBleed)
            }
        }
    }

    @ViewBuilder
    private var card: some View {
        if showsMore {
            SignedReleaseList(releases: history.releases, showsKey: showsKey, flip: flip)
        } else if let run = history.runs.last {
            SignedRunLine(run: run, showsKey: showsKey, flip: flip)
        }
    }

    private func flip() {
        withAnimation(SpotMotion.move) { showsKey.toggle() }
    }
}
