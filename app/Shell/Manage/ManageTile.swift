import OpenspotCore
import SwiftUI

struct ManageTile: View {
    let model: SpotsModel
    let item: ManageItem
    let origin: CGPoint
    @State private var isHovered = false

    var body: some View {
        VStack(alignment: .leading, spacing: SpotTokens.storeTileLineGap) {
            preview
                .frame(maxWidth: .infinity)
                .frame(height: SpotTokens.storePreviewHeight)
                .background(SpotTheme.ink.opacity(SpotTheme.hover), in: SpotRoundShape(radius: SpotTokens.manageRowRadius))
                .clipShape(SpotRoundShape(radius: SpotTokens.manageRowRadius))
                .contentShape(Rectangle())
                .modifier(ManageItemDrag(model: model, id: item.id, origin: origin))
            HStack(spacing: SpotTokens.wordsTileGap) {
                if let spot = item.spot {
                    SettingsSpotIcon(spot: spot, side: SpotTokens.managePlaceIcon)
                }
                Text(item.title)
                    .font(SpotType.strong)
                    .lineLimit(1)
            }
            .padding(.top, SpotTokens.storeTileLineGap)
            Text(item.line)
                .font(SpotType.settingsLine)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            HStack(spacing: SpotTokens.wordsTileGap) {
                foot
            }
            .font(SpotType.settingsLine)
            .frame(minHeight: SpotTokens.settingsBadge)
        }
        .padding(SpotTokens.manageRowPadding)
        .background(SpotTheme.ink.opacity(isHovered ? SpotTheme.fill : SpotTheme.hover), in: SpotRoundShape(radius: SpotTokens.pageTileRadius))
        .onHover { isHovered = $0 }
        .contentShape(Rectangle())
        .onTapGesture { model.openTile(item.id) }
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(item.title)
    }

    @ViewBuilder
    private var preview: some View {
        switch item.kind {
        case .spot(let spot):
            ManageTilePreview(model: model, id: item.id, spot: spot)
        case .store(let spot):
            if let samples = item.samples, samples.drawsCard {
                StoreCardPreview(spot: spot, face: samples.face, size: samples.size, scale: Self.scale(of: samples.size))
            } else {
                SettingsSpotIcon(spot: spot, side: SpotTokens.storePreviewIcon)
            }
        case .page, .row:
            EmptyView()
        }
    }

    static func scale(of size: SpotSize) -> CGFloat {
        let width = SpotTokens.manageTile - 2 * SpotTokens.manageRowPadding
        return min(1, width / SpotTokens.width(columns: size.columns), SpotTokens.storePreviewHeight / SpotTokens.height(rows: size.rows))
    }

    @ViewBuilder
    private var foot: some View {
        switch item.kind {
        case .store:
            Text(item.author ?? "")
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Spacer(minLength: 0)
            if item.isInstalled {
                Text("Installed")
                    .foregroundStyle(.secondary)
            } else {
                Button("Get") { model.getTile(item.id) }
                    .controlSize(.small)
            }
        case .spot:
            Text(item.isOnPanel ? "On the panel" : "Off the panel")
                .foregroundStyle(.secondary)
            Spacer(minLength: 0)
            if item.isRunning {
                Circle()
                    .fill(SpotTheme.settingsDone)
                    .frame(width: SpotTokens.manageDot, height: SpotTokens.manageDot)
            }
        case .page, .row:
            EmptyView()
        }
    }
}
