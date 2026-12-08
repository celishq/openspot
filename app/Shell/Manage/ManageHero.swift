import OpenspotCore
import SwiftUI

struct ManageHero: PageView {
    let model: SpotsModel
    let item: ManageItem
    var wallpaper: CGImage?

    var body: some View {
        bare {
            VStack(alignment: .leading, spacing: SpotTokens.manageHeroGap) {
                stage
                    .padding(.horizontal, -SpotTokens.pageTileBleed)
                ViewThatFits(in: .horizontal) {
                    HStack(alignment: .center, spacing: SpotTokens.manageHeroGap) {
                        words
                        Spacer(minLength: 0)
                        button
                    }
                    VStack(alignment: .leading, spacing: SpotTokens.settingsHeroGap) {
                        words
                        button
                    }
                }
                if let note = item.note {
                    Text(note)
                        .font(SpotType.settingsLine)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            .padding(.bottom, SpotTokens.settingsHeadingGap)
            .onScrollVisibilityChange(threshold: SpotTokens.manageHeroSeen) { [manage = model.manage] isSeen in manage.see(hero: isSeen) }
        }
    }

    @ViewBuilder
    private var stage: some View {
        switch item.kind {
        case .spot(let spot):
            switch item.stage {
            case .card, .onPanel:
                if let entry = model.entry(item.id) {
                    let frame = CGSize(width: SpotTokens.width(columns: entry.size.columns), height: SpotTokens.height(rows: entry.size.rows))
                    ZStack {
                        StoreCardPreview(spot: entry.spot, face: entry.state.face, size: entry.size, scale: 1, state: entry.state)
                            .modifier(ManageLiftedSlot(manage: model.manage, id: item.id, shape: SpotRoundShape(SurfaceEdge(card: entry.size))))
                            .spotShown(!item.isOnPanel)
                        Text("On the Panel")
                            .font(SpotType.settingsLine)
                            .multilineTextAlignment(.center)
                            .foregroundStyle(.secondary)
                            .frame(width: frame.width, height: frame.height)
                            .overlay(SpotRoundShape(radius: SurfaceEdge(card: entry.size).radius).strokeBorder(.tertiary, style: StrokeStyle(lineWidth: SpotTokens.settingsRim, dash: [SpotTokens.manageStageDash])))
                            .spotShown(item.isOnPanel)
                    }
                    .contentShape(Rectangle())
                    .modifier(ManageItemDrag(model: model, id: item.id))
                    .modifier(ManageStageWell())
                }
            case .searchField(let place):
                SettingsPlacePicture(place: place, spot: spot, isOn: true, theme: model.settingsBook.looks.first(where: \.isUsed), wallpaper: wallpaper, exampleSize: CGSize(width: SpotTokens.settingsPlaceWindowIcon, height: SpotTokens.settingsPlaceWindowIcon)) {
                    EmptyView()
                }
                .clipShape(SpotRoundShape(radius: SpotTokens.pageTileRadius))
            }
        case .store(let spot):
            if let store = model.arrangeStore, let page = store.page, page.id == item.id {
                StorePreview(store: store, model: model, page: page, isHero: true)
                    .contentShape(Rectangle())
                    .modifier(ManageItemDrag(model: model, id: item.id))
            } else if let samples = item.samples {
                StoreCardPreview(spot: spot, face: samples.face, size: samples.size, scale: 1)
                    .modifier(ManageStageWell())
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
            let byline = item.byline(from: model.arrangeStore?.page)
            if !byline.isEmpty {
                Text(byline)
                    .font(SpotType.settingsLine)
                    .foregroundStyle(.secondary)
            }
        }
        .fixedSize()
        .textCase(nil)
    }

    @ViewBuilder
    private var button: some View {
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
            .fixedSize()
        }
    }
}
