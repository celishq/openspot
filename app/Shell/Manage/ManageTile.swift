import OpenspotCore
import SwiftUI

struct ManageTile: View {
    let model: SpotsModel
    let item: ManageItem
    let origin: CGPoint

    var body: some View {
        VStack(alignment: .leading, spacing: SpotTokens.manageRowPadding) {
            GeometryReader { box in
                preview(in: box.size)
                    .frame(width: box.size.width, height: box.size.height)
            }
            .frame(height: SpotTokens.storePreviewHeight)
            .background(SpotTheme.ink.opacity(SpotTheme.hover), in: SpotRoundShape(radius: SpotTokens.manageTilePreviewRadius))
            .clipShape(SpotRoundShape(radius: SpotTokens.manageTilePreviewRadius))
            .contentShape(Rectangle())
            .modifier(ManageItemDrag(model: model, id: item.id, origin: origin))
            HStack(spacing: SpotTokens.settingsGroupGap) {
                if let spot = item.spot {
                    SettingsSpotIcon(spot: spot, side: SpotTokens.manageIcon)
                }
                VStack(alignment: .leading, spacing: SpotTokens.settingsLineGap) {
                    Text(item.title)
                        .font(SpotType.strong)
                        .lineLimit(1)
                    Text(item.line)
                        .font(SpotType.settingsLine)
                        .foregroundStyle(.secondary)
                        .lineLimit(1, reservesSpace: true)
                }
                Spacer(minLength: 0)
                marks
                    .font(SpotType.settingsLine)
            }
        }
        .padding(SpotTokens.manageRowPadding)
        .background(SpotTheme.ink.opacity(SpotTheme.hover), in: SpotRoundShape(radius: SpotTokens.pageTileRadius))
        .contentShape(Rectangle())
        .onTapGesture { model.openTile(item.id) }
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(item.title)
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
                SettingsSpotIcon(spot: spot, side: SpotTokens.storePreviewIcon)
            }
        case .page, .row:
            EmptyView()
        }
    }

    static func scale(of size: SpotSize, in box: CGSize) -> CGFloat {
        min(1, (box.width - 2 * SpotTokens.manageRowPadding) / SpotTokens.width(columns: size.columns), box.height / SpotTokens.height(rows: size.rows))
    }

    @ViewBuilder
    private var marks: some View {
        switch item.kind {
        case .store:
            if item.isInstalled {
                Text("Installed")
                    .foregroundStyle(.secondary)
            } else {
                Button("Get") { model.getTile(item.id) }
                    .controlSize(.small)
            }
        case .spot:
            if item.isRunning {
                Circle()
                    .fill(SpotTheme.settingsDone)
                    .frame(width: SpotTokens.manageDot, height: SpotTokens.manageDot)
            }
            if item.isOffPanel {
                Text("Off panel")
                    .foregroundStyle(.secondary)
            }
        case .page, .row:
            EmptyView()
        }
    }
}
