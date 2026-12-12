import OpenspotCore
import SwiftUI

struct HubRow: View {
    let model: SpotsModel
    let item: HubListItem

    var body: some View {
        HStack(spacing: 0) {
            Label {
                Text(item.title)
                    .lineLimit(1)
            } icon: {
                HubItemIcon(model: model, item: item, side: SpotTokens.hubListIcon)
                    .modifier(HubLiftedSlot(hub: model.hub, id: item.id, shape: SpotRoundShape(radius: SpotTokens.hubListIcon * SpotTokens.settingsTileCorner)))
            }
            Spacer(minLength: SpotTokens.hubRowPadding)
            if let mark = item.mark {
                HubRowMark(mark: mark)
                    .fixedSize()
            }
        }
        .frame(height: SpotTokens.hubListRow)
        .modifier(HubItemDrag(model: model, id: item.id))
        .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }) { [model, item] rect in
            model.hub.keep(row: item.id, at: rect)
        }
        .onDisappear { [model, item] in model.hub.keep(row: item.id, at: nil) }
        .help(item.note ?? "")
        .accessibilityLabel(item.title)
    }
}
