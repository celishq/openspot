import OpenspotCore
import SwiftUI

extension SettingsView {
    var contextMenuPage: some View {
        let orders = model.contextMenuOrders
        let order = orders.first { $0.type == contextType } ?? orders.first
        return Group {
            title(of: .contextMenu)
            typeTiles(orders, shown: order?.type)
            if let order {
                menuPreview(order)
            }
        }
    }

    private func typeTiles(_ orders: [ContextMenuOrder], shown: Thing.ContentType?) -> some View {
        Section {} header: {
            LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: SpotTokens.pageTileGap), count: SpotTokens.settingsTypeColumns), spacing: SpotTokens.pageTileGap) {
                ForEach(orders) { order in
                    typeTile(order.type, isShown: order.type == shown)
                }
            }
            .padding(.horizontal, -SpotTokens.pageTileBleed)
            .textCase(nil)
            .foregroundStyle(.primary)
        }
    }

    private func typeTile(_ type: Thing.ContentType, isShown: Bool) -> some View {
        let shape = SpotRoundShape(radius: SpotTokens.pageTileRadius)
        return Button { contextType = type } label: {
            HStack(spacing: SpotTokens.settingsLookWords) {
                Image(systemName: type.symbol)
                Text(type.title)
                    .lineLimit(1)
            }
            .font(SpotType.settingsPageLine)
            .frame(maxWidth: .infinity)
            .frame(height: SpotTokens.settingsTypeTile)
            .background(shape.fill(Color.primary.opacity(SpotTheme.settingsQuietFill)))
            .overlay(shape.strokeBorder(isShown ? Color.accentColor : .clear, lineWidth: SpotTokens.settingsLookRing))
            .contentShape(shape)
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isShown ? .isSelected : [])
    }

    private func menuPreview(_ order: ContextMenuOrder) -> some View {
        let menu = ActionMenu(order: order)
        let height = SpotTokens.menuHeight(rows: menu.fullLines)
        let frame = ActionMenuFrame(item: .zero, height: height, bounds: CGRect(x: 0, y: 0, width: SpotTokens.menuWidth, height: height))
        let line = order.sharedWith.map { "The same order as \($0.title) until you change it. " } ?? ""
        return Section {
            VStack(spacing: SpotTokens.pageTileGap) {
                SpotActionMenuView(menu: menu, frame: frame, onPress: { _ in }, onMove: { move(from: $0, to: $1, in: order) }, selection: { -1 })
                    .id(order.type)
                    .background(Color.clear.spotGlass(in: SpotRoundShape(radius: SpotActionMenuView.radius)))
                Text("\(line)Drag an action to change its place. In the panel, ⌥⏎ makes an action first.")
                    .font(SpotType.settingsLine)
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                if order.isOwn {
                    Button("Reset Order") { model.resetActionOrder(of: order.type) }
                        .controlSize(.small)
                }
            }
            .frame(maxWidth: .infinity)
        }
    }

    private func move(from: Int, to: Int, in order: ContextMenuOrder) {
        var ids = order.actions.map(\.id)
        guard ids.indices.contains(from), ids.indices.contains(to) else { return }
        ids.insert(ids.remove(at: from), at: to)
        model.orderActions(ids, of: order.type)
    }
}
