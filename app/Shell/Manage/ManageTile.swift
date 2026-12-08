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
            ManageItemStage(model: model, item: item, origin: origin)
                .frame(height: SpotTokens.manageStage)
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
        .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }) { [model, item, origin] rect in
            model.manage.keep(row: item.id, at: rect.offsetBy(dx: -origin.x, dy: -origin.y))
        }
        .onDisappear { [model, item] in model.manage.keep(row: item.id, at: nil) }
        .accessibilityAddTraits(.isButton)
        .accessibilityLabel(item.title)
    }

    static func scale(of size: SpotSize, in box: CGSize, limit: CGFloat = 1) -> CGFloat {
        let room = 2 * SpotTokens.storeTilePadding
        return min(limit, (box.width - room) / SpotTokens.width(columns: size.columns), (box.height - room) / SpotTokens.height(rows: size.rows))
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
