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
                SampleStage(spot: page.spot, samples: page.samples, shown: shown, showSize: show(size:), showSample: show(sample:)) { _ in EmptyModifier() }
                    .padding(.horizontal, -SpotTokens.pageTileBleed)
            }
            bare { title }
            bare {
                VStack(spacing: 0) {
                    Divider()
                    HubFactStrip(page: page, showsRuns: true)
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

    private func show(size: SampleSize) {
        guard let shown, let sample = page.samples.sample(shown.sample) else { return }
        self.shown = page.samples.choice(of: sample, keeping: size)
    }

    private func show(sample id: String) {
        guard let shown, let sample = page.samples.sample(id) else { return }
        self.shown = page.samples.choice(of: sample, keeping: shown.size)
    }
}
