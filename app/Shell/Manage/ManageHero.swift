import OpenspotCore
import SwiftUI

struct ManageHero: PageView {
    let model: SpotsModel
    let item: ManageItem

    var body: some View {
        bare {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: SpotTokens.manageHeroGap) {
                    stage
                    words
                }
                VStack(alignment: .leading, spacing: SpotTokens.manageHeroGap) {
                    stage
                    words
                }
            }
            .padding(.bottom, SpotTokens.settingsHeadingGap)
            .onScrollVisibilityChange(threshold: SpotTokens.manageHeroSeen) { [manage = model.manage] isSeen in manage.see(hero: isSeen) }
        }
    }

    @ViewBuilder
    private var stage: some View {
        switch item.kind {
        case .spot:
            if let entry = model.entry(item.id) {
                let frame = CGSize(width: SpotTokens.width(columns: entry.size.columns), height: SpotTokens.height(rows: entry.size.rows))
                ZStack {
                    StoreCardPreview(spot: entry.spot, face: entry.state.face, size: entry.size, scale: 1, state: entry.state)
                        .spotShown(!item.isOnPanel)
                    Text("On the Panel")
                        .font(SpotType.settingsLine)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.secondary)
                        .frame(width: frame.width, height: frame.height)
                        .background(SpotTheme.well, in: SpotRoundShape(radius: SurfaceEdge(card: entry.size).radius))
                        .spotShown(item.isOnPanel)
                }
                .contentShape(Rectangle())
                .modifier(ManageItemDrag(model: model, id: item.id))
            }
        case .store(let spot):
            if let store = model.arrangeStore, let page = store.page, page.id == item.id {
                StorePreview(store: store, model: model, page: page, isHero: true)
                    .fixedSize()
                    .contentShape(Rectangle())
                    .modifier(ManageItemDrag(model: model, id: item.id))
            } else if let samples = item.samples {
                StoreCardPreview(spot: spot, face: samples.face, size: samples.size, scale: 1)
            }
        case .page, .account, .row:
            EmptyView()
        }
    }

    private var words: some View {
        VStack(alignment: .leading, spacing: SpotTokens.settingsTitleGap) {
            Text(item.title)
                .font(SpotType.settingsHero)
                .foregroundStyle(.primary)
            if !item.line.isEmpty {
                Text(item.line)
                    .font(SpotType.settingsPageLine)
                    .foregroundStyle(.secondary)
            }
            let byline = item.byline(from: model.arrangeStore?.page)
            if !byline.isEmpty {
                Text(byline)
                    .font(SpotType.settingsLine)
                    .foregroundStyle(.secondary)
            }
            if let offer = item.offer {
                Button { model.takeOffer() } label: {
                    ZStack {
                        Text(offer.title)
                            .spotShown(offer != .installing)
                        ProgressView()
                            .controlSize(.small)
                            .spotShown(offer == .installing)
                    }
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .controlSize(.large)
                .disabled(offer == .installing)
                .accessibilityLabel(offer.title)
                .padding(.top, SpotTokens.settingsHeroGap)
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .frame(minWidth: SpotTokens.manageHeroWords, idealWidth: SpotTokens.manageHeroWords, maxWidth: .infinity, alignment: .leading)
        .textCase(nil)
    }
}
