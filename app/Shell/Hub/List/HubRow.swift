import OpenspotCore
import SwiftUI

struct HubRow: View {
    let model: SpotsModel
    let item: HubListItem

    var body: some View {
        let isAccount = item.kind == .page(.account)
        HStack(spacing: 0) {
            if isAccount {
                HubAccountLabel(item: item, icon: icon(side: SpotTokens.hubAccountIcon))
            } else {
                Label {
                    Text(item.title)
                        .lineLimit(1)
                } icon: {
                    icon(side: SpotTokens.hubListIcon)
                }
            }
            Spacer(minLength: SpotTokens.hubRowPadding)
            if let mark = item.mark {
                HubRowMark(mark: mark)
                    .fixedSize()
            }
        }
        .frame(height: isAccount ? SpotTokens.hubAccountRow : SpotTokens.hubListRow)
        .modifier(HubItemDrag(model: model, id: item.id))
        .modifier(HubRowNote(note: item.note))
        .accessibilityLabel(item.title)
    }

    private func icon(side: CGFloat) -> some View {
        Group {
            if item.kind == .page(.account) {
                HubItemIcon(model: model, kind: item.kind, side: side)
            } else {
                HubIconPicture(model: model, kind: item.kind, side: side)
            }
        }
        .modifier(HubLiftedSlot(hub: model.hub, id: item.id, shape: SpotRoundShape(radius: side * SpotTokens.pageTileCorner)))
    }
}
