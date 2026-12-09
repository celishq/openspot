import OpenspotCore
import SwiftUI

struct ManageHero: PageView {
    let model: SpotsModel
    let item: ManageItem
    let part: ManagePart
    var wallpaper: CGImage?

    var body: some View {
        bare {
            switch part {
            case .stage:
                stage
                    .padding(.horizontal, -SpotTokens.pageTileBleed)
            default:
                VStack(alignment: .leading, spacing: SpotTokens.manageHeroGap) {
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
            }
        }
    }

    @ViewBuilder
    private var stage: some View {
        switch item.kind {
        case .spot(let spot):
            switch item.stage(isPaneShown: model.manage.isPaneShown) {
            case .card:
                if let entry = model.entry(item.id) {
                    StoreCardPreview(spot: entry.spot, face: entry.state.face, size: entry.size, scale: 1, state: entry.state)
                        .modifier(ManageLiftedSlot(manage: model.manage, id: item.id, shape: SpotRoundShape(SurfaceEdge(card: entry.size))))
                        .contentShape(Rectangle())
                        .modifier(ManageItemDrag(model: model, id: item.id))
                        .modifier(ManageStageWell())
                }
            case .onPanel:
                if let entry = model.entry(item.id) {
                    let edge = SurfaceEdge(card: entry.size)
                    Text("On the Panel")
                        .font(SpotType.settingsLine)
                        .multilineTextAlignment(.center)
                        .foregroundStyle(.secondary)
                        .frame(width: SpotTokens.width(columns: entry.size.columns), height: SpotTokens.height(rows: entry.size.rows))
                        .overlay(SpotRoundShape(radius: edge.radius).strokeBorder(.tertiary, style: StrokeStyle(lineWidth: SpotTokens.settingsRim, dash: [SpotTokens.manageStageDash])))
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
            } else if let samples = model.samples(of: item.id) {
                StoreCardPreview(spot: spot, face: samples.face, size: samples.size, scale: 1)
                    .modifier(ManageStageWell())
            }
        case .page, .account, .row:
            EmptyView()
        }
    }

    private var words: some View {
        HStack(spacing: SpotTokens.settingsRowGap) {
            ManageItemIcon(model: model, item: item, side: SpotTokens.settingsCompactTile)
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
        if let action = item.action {
            if action == .openInLibrary {
                Button(action.title) { model.takeAction() }
                    .buttonStyle(.bordered)
                    .buttonBorderShape(.capsule)
                    .controlSize(.large)
                    .fixedSize()
            } else {
                Button { model.takeAction() } label: {
                    ZStack {
                        Text(action.title)
                            .spotShown(action != .installing)
                        ProgressView()
                            .controlSize(.small)
                            .spotShown(action == .installing)
                    }
                }
                .buttonStyle(.borderedProminent)
                .buttonBorderShape(.capsule)
                .controlSize(.large)
                .disabled(action == .installing)
                .accessibilityLabel(action.title)
                .fixedSize()
            }
        }
    }
}
