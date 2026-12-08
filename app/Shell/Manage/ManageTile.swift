import OpenspotCore
import SwiftUI

struct ManageTile: View {
    let model: SpotsModel
    let item: ManageItem
    let isPicked: Bool
    let origin: CGPoint

    var body: some View {
        let shape = SpotRoundShape(radius: SpotTokens.pageTileRadius)
        VStack(alignment: .leading, spacing: 0) {
            GeometryReader { box in
                preview(in: box.size)
                    .frame(width: box.size.width, height: box.size.height)
            }
            .frame(height: SpotTokens.manageStage)
            .background(stage)
            .contentShape(Rectangle())
            .modifier(ManageItemDrag(model: model, id: item.id, origin: origin))
            VStack(alignment: .leading, spacing: SpotTokens.manageRowGap) {
                HStack(alignment: .firstTextBaseline, spacing: SpotTokens.settingsGroupGap) {
                    Text(item.title)
                        .font(SpotType.strong)
                        .lineLimit(1)
                    Spacer(minLength: 0)
                    marks
                        .font(SpotType.settingsCap)
                }
                Text(item.line)
                    .font(SpotType.settingsLine)
                    .foregroundStyle(.secondary)
                    .lineLimit(2, reservesSpace: true)
                    .frame(maxWidth: .infinity, alignment: .topLeading)
            }
            .padding(SpotTokens.storeTilePadding)
        }
        .background(SpotTheme.manageTileFace, in: shape)
        .clipShape(shape)
        .overlay(shape.strokeBorder(SpotTheme.ink.opacity(SpotTheme.settingsRim), lineWidth: SpotTokens.settingsRim))
        .overlay(shape.strokeBorder(isPicked ? SpotTheme.settingsSelection : .clear, lineWidth: SpotTokens.manageTileRing))
        .contentShape(shape)
        .onTapGesture { ManageRow.click(item.id, in: model) }
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(item.title)
    }

    @ViewBuilder
    private var stage: some View {
        if let spot = item.spot {
            let tint = spot.fileIcon == nil ? SpotTheme.settingsSpot(spot.id, symbol: spot.symbol) : SpotTheme.ink.color
            LinearGradient(colors: [tint.opacity(SpotTheme.manageStageTop), tint.opacity(SpotTheme.manageStageBottom)], startPoint: .top, endPoint: .bottom)
        }
    }

    @ViewBuilder
    private func preview(in box: CGSize) -> some View {
        switch item.kind {
        case .spot(let spot):
            ManageTilePreview(model: model, id: item.id, spot: spot, box: box)
        case .store(let spot):
            if let samples = item.samples, samples.drawsCard {
                StoreCardPreview(spot: spot, face: samples.face, size: samples.size, scale: Self.scale(of: samples.size, in: box))
            } else {
                ManageTileIcon(spot: spot)
            }
        case .page(let section):
            SettingsTile(symbol: section.symbol, color: SpotTheme.settings(section), side: SpotTokens.manageStageIcon)
        case .account:
            ManageAccountIcon(model: model, side: SpotTokens.manageStageIcon)
        case .row:
            EmptyView()
        }
    }

    static func scale(of size: SpotSize, in box: CGSize) -> CGFloat {
        let room = 2 * SpotTokens.storeTilePadding
        return min(1, (box.width - room) / SpotTokens.width(columns: size.columns), (box.height - room) / SpotTokens.height(rows: size.rows))
    }

    @ViewBuilder
    private var marks: some View {
        switch item.kind {
        case .store:
            if item.isInstalled {
                Text("Installed")
                    .foregroundStyle(.secondary)
            } else {
                Button { model.getTile(item.id) } label: {
                    Text("Get")
                        .foregroundStyle(SpotTheme.settingsSelection)
                        .padding(.horizontal, SpotTokens.manageRowPadding)
                        .padding(.vertical, SpotTokens.manageRowGap)
                        .background(SpotTheme.ink.opacity(SpotTheme.fill), in: Capsule())
                        .contentShape(Capsule())
                }
                .buttonStyle(.plain)
            }
        case .spot:
            HStack(spacing: SpotTokens.manageRowPadding) {
                if item.isOffPanel {
                    Text("Off panel")
                        .foregroundStyle(.secondary)
                }
                if item.isRunning {
                    Circle()
                        .fill(SpotTheme.settingsDone)
                        .frame(width: SpotTokens.manageDot, height: SpotTokens.manageDot)
                }
            }
        case .page, .account, .row:
            EmptyView()
        }
    }
}
