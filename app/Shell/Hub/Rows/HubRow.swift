import OpenspotCore
import SwiftUI

struct HubRow: View {
    let model: SpotsModel
    let item: HubListItem

    var body: some View {
        let isAccount = item.kind == .page(.account)
        HStack(spacing: 0) {
            if item.spot != nil {
                HubRowLabel(title: item.title, line: item.line, icon: icon(side: SpotTokens.hubSpotIcon))
            } else if isAccount {
                HubRowLabel(title: item.title, line: item.line, icon: icon(side: SpotTokens.hubAccountIcon))
                    .fontWeight(.semibold)
            } else {
                Label {
                    Text(item.title)
                        .lineLimit(1)
                } icon: {
                    icon(side: SpotTokens.hubListIcon)
                }
            }
            Spacer(minLength: SpotTokens.hubRowPadding)
            if let level = item.offered?.level, level.isMarked {
                Image(systemName: level.symbol)
                    .foregroundStyle(.secondary)
                    .padding(.trailing, SpotTokens.hubRowPadding)
                    .help(level.title)
                    .accessibilityLabel(level.title)
            }
            if item.mark == .get {
                Button { model.get(item.id) } label: { HubRowMark(mark: .get) }
                    .buttonStyle(.plain)
                    .fixedSize()
            } else if let mark = item.mark {
                HubRowMark(mark: mark)
                    .fixedSize()
            }
        }
        .frame(height: item.spot != nil ? SpotTokens.hubSpotRow : isAccount ? SpotTokens.hubAccountRow : SpotTokens.hubListRow)
        .modifier(HubItemDrag(model: model, id: item.id))
        .modifier(HubRowNote(note: item.note))
        .accessibilityLabel(item.title)
    }

    private func icon(side: CGFloat) -> some View {
        HubItemIcon(model: model, icon: item.icon, side: side)
            .modifier(HubLiftedSlot(hub: model.hub, id: item.id, shape: SpotRoundShape(radius: side * SpotTokens.pageTileCorner)))
    }
}
