import OpenspotCore
import SwiftUI

extension SettingsView {
    var contextMenuPage: some View {
        let orders = model.contextMenuOrders
        let order = orders.first { $0.type == contextType } ?? orders.first
        return Group {
            title(of: .contextMenu)
            if let order {
                menuPreview(order, among: orders)
            }
        }
    }

    private func typeList(_ orders: [ContextMenuOrder], shown: Thing.ContentType) -> some View {
        VStack(spacing: SpotTokens.settingsLineGap) {
            ForEach(orders) { order in
                typeRow(order.type, isShown: order.type == shown)
            }
        }
        .frame(width: SpotTokens.settingsTypeList)
    }

    private func typeRow(_ type: Thing.ContentType, isShown: Bool) -> some View {
        let shape = SpotRoundShape(radius: SpotTokens.settingsTypeRowRadius)
        return Button { contextType = type } label: {
            HStack(spacing: SpotTokens.settingsLookWords) {
                Image(systemName: type.symbol)
                    .frame(width: SpotTokens.settingsRowTile)
                Text(type.title)
                    .lineLimit(1)
                Spacer(minLength: 0)
            }
            .padding(.horizontal, SpotTokens.settingsLookWords)
            .frame(height: SpotTokens.settingsTypeRow)
            .foregroundStyle(isShown ? SpotTheme.settingsTileInk : .primary)
            .background(isShown ? SpotTheme.settingsSelection : .clear, in: shape)
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isShown ? .isSelected : [])
    }

    private func menuPreview(_ order: ContextMenuOrder, among orders: [ContextMenuOrder]) -> some View {
        let menu = ActionMenu(order: order)
        let height = SpotTokens.menuHeight(rows: menu.fullLines)
        let frame = ActionMenuFrame(item: .zero, height: height, bounds: CGRect(x: 0, y: 0, width: SpotTokens.menuWidth, height: height))
        let line = order.sharedWith.map { "The same order as \($0.title) until you change it. " } ?? ""
        return Section {
            HStack(alignment: .top, spacing: SpotTokens.settingsCompactGap) {
                typeList(orders, shown: order.type)
                Divider()
                VStack(spacing: SpotTokens.pageTileGap) {
                    SpotActionMenuView(menu: menu, frame: frame, onPress: { _ in }, onMove: { move(from: $0, to: $1, in: order) }, grabs: true, selection: { -1 })
                        .id(order.type)
                        .background(Color.clear.spotGlass(in: SpotRoundShape(radius: SpotActionMenuView.radius)))
                    Text("\(line)Drag an action to change its place. In the panel, ⌥⏎ makes an action first.")
                        .font(SpotType.settingsLine)
                        .foregroundStyle(.secondary)
                        .multilineTextAlignment(.center)
                        .fixedSize(horizontal: false, vertical: true)
                    if order.isOwn {
                        Button("Reset Order") { model.resetActionOrder(of: order.type) }
                            .controlSize(.small)
                    }
                }
                .frame(maxWidth: .infinity)
            }
        }
    }

    private func move(from: Int, to: Int, in order: ContextMenuOrder) {
        var ids = order.actions.map(\.id)
        guard ids.indices.contains(from), ids.indices.contains(to) else { return }
        ids.insert(ids.remove(at: from), at: to)
        model.orderActions(ids, of: order.type)
    }
}
