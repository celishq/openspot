import OpenspotCore
import SwiftUI

struct SpotFilePage: PageView {
    let page: StorePage
    @State private var shown: SampleChoice?

    init(page: StorePage) {
        self.page = page
        _shown = State(initialValue: page.samples.first)
    }

    var body: some View {
        Form {
            bare {
                SampleStage(spot: page.spot, samples: page.samples, shown: shown, showSize: { shown = page.samples.choice(after: shown, size: $0) }, showSample: { shown = page.samples.choice(after: shown, sample: $0) }) { _ in EmptyModifier() }
                    .padding(.horizontal, -SpotTokens.pageTileBleed)
            }
            bare { title }
            if page.history.isSigned { SignedHistorySection(history: page.history) }
            bare {
                VStack(spacing: 0) {
                    Divider()
                    HubFactStrip(page: page)
                    Divider()
                }
                .padding(.horizontal, -SpotTokens.pageTileBleed)
            }
            if let warning = page.warning {
                Section {
                    RemarkLine(remark: warning)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            canDoGroup(page)
            bare { ReadmeView(blocks: page.shown, readme: page.readme.text, name: page.spot.name) }
        }
        .formStyle(.grouped)
    }

    private var title: some View {
        HStack(spacing: SpotTokens.pageRowGap) {
            SettingsSpotIcon(spot: page.spot, side: SpotTokens.pageCompactTile)
            VStack(alignment: .leading, spacing: SpotTokens.pageTitleGap) {
                Text(page.spot.name)
                    .font(SpotType.pageHero)
                if let detail = page.spot.subtitle {
                    Text(detail)
                        .font(SpotType.pageLine)
                        .foregroundStyle(.secondary)
                }
            }
        }
    }
}
