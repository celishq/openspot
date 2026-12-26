import OpenspotCore
import SwiftUI

struct HubItemStage: PageView {
    let model: SpotsModel
    let item: HubListItem
    var wallpaper: CGImage?

    var body: some View {
        if hasStage {
            bare(gap: item.own == nil ? SpotTokens.pageHeadingGap : 0) {
                stage
                    .padding(.horizontal, -SpotTokens.pageTileBleed)
            }
        }
    }

    private var hasStage: Bool {
        switch item.kind {
        case .own(let own): own.stage(isPaneShown: model.hub.pane.isShown) != nil
        case .store: true
        case .page, .setting: false
        }
    }

    @ViewBuilder
    private var stage: some View {
        switch item.kind {
        case .own(let own):
            switch own.stage(isPaneShown: model.hub.pane.isShown) {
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
                SettingsPlacePicture(place: place, spot: own.spot, theme: model.settingsBook.looks.first(where: \.isUsed), wallpaper: wallpaper)
                    .clipShape(SpotRoundShape(radius: SpotTokens.pageTileRadius))
            case .picture(let url):
                if item.place == .offPanel {
                    picture(url).modifier(HubCardLift(model: model, id: item.id, size: own.size ?? own.spot.size)).modifier(StageWell())
                } else {
                    picture(url).modifier(StageWell())
                }
            case nil:
                EmptyView()
            }
        case .store(let store):
            if let store = model.hubStore, let page = store.page, page.id == item.id {
                StorePreview(store: store, model: model, page: page)
            } else {
                let card = model.sampleCard(of: store.spot, id: item.id)
                CardPreview(spot: store.spot, card: card, scale: 1)
                    .modifier(HubCardLift(model: model, id: item.id, size: card.size))
                    .modifier(StageWell())
            }
        case .page, .setting:
            EmptyView()
        }
    }

    private func picture(_ url: URL) -> some View {
        SettingsPicture(url: url, side: SpotTokens.pageStagePictureHeight, fit: .fit)
            .frame(height: SpotTokens.pageStagePictureHeight)
            .clipShape(SpotRoundShape(radius: SpotTokens.pagePictureCorner))
            .accessibilityHidden(true)
    }
}
