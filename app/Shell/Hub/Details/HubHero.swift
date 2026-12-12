import OpenspotCore
import SwiftUI

struct HubHero: PageView {
    let model: SpotsModel
    let item: HubListItem
    let part: HubPart
    var wallpaper: CGImage?

    var body: some View {
        bare {
            switch part {
            case .stage:
                stage
                    .padding(.horizontal, -SpotTokens.pageTileBleed)
                    .padding(.bottom, SpotTokens.hubHeroGap)
            default:
                VStack(alignment: .leading, spacing: SpotTokens.hubHeroGap) {
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .center, spacing: SpotTokens.hubHeroGap) {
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
            }
        }
    }

    @ViewBuilder
    private var stage: some View {
        switch item.kind {
        case .spot(let spot):
            switch item.stage(isPaneShown: model.hub.isPaneShown) {
            case .card:
                if let entry = model.entry(item.id) {
                    StoreCardPreview(spot: entry.spot, face: entry.state.face, size: entry.size, scale: 1, state: entry.state)
                        .modifier(HubCardLift(model: model, id: item.id, size: entry.size))
                        .modifier(HubStageWell())
                }
            case .onPanel:
                if let entry = model.entry(item.id) {
                    let edge = SurfaceEdge(card: entry.size)
                    Text("On the Panel")
                        .font(SpotType.settingsLine)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.secondary)
                        .frame(width: SpotTokens.width(columns: entry.size.columns), height: SpotTokens.height(rows: entry.size.rows))
                        .overlay(SpotRoundShape(radius: edge.radius).strokeBorder(.tertiary, style: StrokeStyle(lineWidth: SpotTokens.settingsRim, dash: [SpotTokens.hubStageDash])))
                        .modifier(HubStageWell())
                }
            case .searchField(let place):
                SettingsPlacePicture(place: place, spot: spot, theme: model.settingsBook.looks.first(where: \.isUsed), wallpaper: wallpaper)
                    .clipShape(SpotRoundShape(radius: SpotTokens.pageTileRadius))
            }
        case .store(let spot):
            if let store = model.hubStore, let page = store.page, page.id == item.id {
                StorePreview(store: store, model: model, page: page)
            } else {
                let card = model.storeCard(of: spot, id: item.id)
                StoreCardPreview(spot: spot, card: card, scale: 1)
                    .modifier(HubCardLift(model: model, id: item.id, size: card.size))
                    .modifier(HubStageWell())
            }
        case .page, .account, .row:
            EmptyView()
        }
    }

    private var words: some View {
        HStack(spacing: SpotTokens.settingsRowGap) {
            HubItemIcon(model: model, item: item, side: SpotTokens.settingsCompactTile)
            VStack(alignment: .leading, spacing: SpotTokens.settingsTitleGap) {
                Text(item.title)
                    .font(SpotType.settingsHero)
                    .foregroundStyle(.primary)
                if !item.line.isEmpty {
                    Text(item.line)
                        .font(SpotType.settingsLine)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .fixedSize()
        .textCase(nil)
    }

    @ViewBuilder
    private var button: some View {
        if let action = item.offer {
            if action == .openInSpots {
                Button(action.title) { model.takeOffer() }
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.capsule)
                    .controlSize(.large)
                    .fixedSize()
            } else {
                HStack(spacing: SpotTokens.hubHeroGap) {
                    if item.proposal != nil {
                        HubRejectButton(model: model, isDisabled: item.isOfferRunning)
                    }
                    Button { model.takeOffer() } label: {
                        ZStack {
                            Text(action.title)
                                .spotShown(!item.isOfferRunning)
                            ProgressView()
                                .controlSize(.small)
                                .spotShown(item.isOfferRunning)
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
                    .controlSize(.large)
                    .disabled(item.isOfferRunning)
                    .accessibilityLabel(item.isOfferRunning ? action.runningTitle : action.title)
                    .fixedSize()
                }
            }
        }
    }
}
