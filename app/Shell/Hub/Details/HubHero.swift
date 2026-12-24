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
            default:
                VStack(alignment: .leading, spacing: SpotTokens.hubHeroGap) {
                    ViewThatFits(in: .horizontal) {
                        HStack(alignment: .center, spacing: SpotTokens.hubHeroGap) {
                            words
                            Spacer(minLength: 0)
                            button
                        }
                        VStack(alignment: .leading, spacing: SpotTokens.pageHeroGap) {
                            words
                            button
                        }
                    }
                    if let note = item.note {
                        Text(note)
                            .font(SpotType.pageLine)
                            .foregroundStyle(.secondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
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
                    CardPreview(spot: entry.spot, face: entry.state.face, size: entry.size, scale: 1, state: entry.state)
                        .modifier(HubCardLift(model: model, id: item.id, size: entry.size))
                        .modifier(StageWell())
                }
            case .onPanel:
                if let entry = model.entry(item.id) {
                    let edge = SurfaceEdge(card: entry.size)
                    Text("On the Panel")
                        .font(SpotType.pageLine)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.secondary)
                        .frame(width: SpotTokens.width(columns: entry.size.columns), height: SpotTokens.height(rows: entry.size.rows))
                        .overlay(SpotRoundShape(radius: edge.radius).strokeBorder(.tertiary, style: StrokeStyle(lineWidth: SpotTokens.pageRim, dash: [SpotTokens.hubStageDash])))
                        .modifier(StageWell())
                }
            case .searchField(let place):
                SettingsPlacePicture(place: place, spot: spot, theme: model.settingsBook.looks.first(where: \.isUsed), wallpaper: wallpaper)
                    .clipShape(SpotRoundShape(radius: SpotTokens.pageTileRadius))
            case .picture(let url):
                if item.panel == .off {
                    picture(url).modifier(HubCardLift(model: model, id: item.id, size: item.size ?? spot.size)).modifier(StageWell())
                } else {
                    picture(url).modifier(StageWell())
                }
            case .background:
                EmptyView()
            }
        case .store(let spot):
            if let store = model.hubStore, let page = store.page, page.id == item.id {
                StorePreview(store: store, model: model, page: page)
            } else {
                let card = model.sampleCard(of: spot, id: item.id)
                CardPreview(spot: spot, card: card, scale: 1)
                    .modifier(HubCardLift(model: model, id: item.id, size: card.size))
                    .modifier(StageWell())
            }
        case .page, .pageOf, .row:
            EmptyView()
        }
    }

    private func picture(_ url: URL) -> some View {
        SettingsPicture(url: url, side: SpotTokens.pageStagePictureHeight, fit: .fit)
            .frame(height: SpotTokens.pageStagePictureHeight)
            .clipShape(SpotRoundShape(radius: SpotTokens.pagePictureCorner))
            .accessibilityHidden(true)
    }

    private var words: some View {
        HStack(spacing: SpotTokens.pageRowGap) {
            HubItemIcon(model: model, kind: item.kind, side: SpotTokens.pageCompactTile)
            VStack(alignment: .leading, spacing: SpotTokens.pageTitleGap) {
                Text(item.title)
                    .font(SpotType.pageHero)
                    .foregroundStyle(.primary)
                if !item.line.isEmpty {
                    Text(item.line)
                        .font(SpotType.pageLine)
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
            } else if case .judged = action {
                Button(action.title) {}
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.capsule)
                    .controlSize(.large)
                    .disabled(true)
                    .fixedSize()
            } else {
                let isRunning = item.act != nil && item.act != .judging(.rejected)
                HStack(spacing: SpotTokens.hubHeroGap) {
                    if item.proposal != nil {
                        HubRejectButton(model: model, item: item)
                    }
                    Button { model.takeOffer() } label: {
                        HubOfferLabel(title: action.title, isRunning: isRunning)
                    }
                    .buttonStyle(.borderedProminent)
                    .buttonBorderShape(.capsule)
                    .controlSize(.large)
                    .disabled(item.act != nil)
                    .accessibilityLabel(isRunning ? item.act?.title ?? action.title : action.title)
                    .fixedSize()
                }
            }
        }
    }
}
