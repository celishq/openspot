import OpenspotCore
import SwiftUI

struct ManageRow: View {
    let model: SpotsModel
    let item: ManageItem

    var body: some View {
        HStack(spacing: 0) {
            Label {
                Text(item.title)
                    .lineLimit(1)
            } icon: {
                ManageItemIcon(model: model, item: item, side: SpotTokens.manageListIcon)
                    .modifier(ManageLiftedSlot(manage: model.manage, id: item.id, shape: SpotRoundShape(radius: SpotTokens.manageListIcon * SpotTokens.settingsTileCorner)))
            }
            Spacer(minLength: SpotTokens.manageRowPadding)
            if let mark = item.mark {
                ManageRowMark(mark: mark)
                    .fixedSize()
            }
        }
        .frame(height: SpotTokens.manageListRow)
        .modifier(ManageItemDrag(model: model, id: item.id))
        .onGeometryChange(for: CGRect.self, of: { $0.frame(in: .global) }) { [model, item] rect in
            model.manage.keep(row: item.id, at: rect)
        }
        .onDisappear { [model, item] in model.manage.keep(row: item.id, at: nil) }
        .help(item.note ?? "")
        .accessibilityLabel(item.title)
    }
}
