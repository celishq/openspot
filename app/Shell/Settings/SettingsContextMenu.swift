import OpenspotCore
import SwiftUI

struct SettingsContextMenu: View {
    let model: SpotsModel
    let orders: [ContextMenuOrder]
    @Binding var type: Thing.ContentType

    var body: some View {
        if let order = orders.first(where: { $0.type == type }) ?? orders.first {
            Section {
                HStack(alignment: .top, spacing: SpotTokens.settingsCompactGap) {
                    types(shown: order.type)
                    Divider()
                    menu(of: order)
                }
            }
        }
    }

    private func types(shown: Thing.ContentType) -> some View {
        VStack(spacing: SpotTokens.settingsLineGap) {
            ForEach(orders) { order in
                row(of: order.type, isShown: order.type == shown)
            }
        }
        .frame(width: SpotTokens.settingsTypeList)
    }

    private func row(of shown: Thing.ContentType, isShown: Bool) -> some View {
        let shape = SpotRoundShape(radius: SpotTokens.settingsTypeRowRadius)
        return Button { type = shown } label: {
            HStack(spacing: SpotTokens.settingsLookWords) {
                Image(systemName: shown.symbol)
                    .frame(width: SpotTokens.settingsRowTile)
                Text(shown.title)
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

    private func menu(of order: ContextMenuOrder) -> some View {
        let menu = ActionMenu.preview(of: order)
        let height = SpotTokens.menuHeight(rows: menu.fullLines)
        let frame = ActionMenuFrame(item: .zero, height: height, bounds: CGRect(x: 0, y: 0, width: SpotTokens.menuWidth, height: height))
        let line = order.sharedWith.map { "The same order as \($0.title) until you change it. " } ?? ""
        return VStack(spacing: SpotTokens.pageTileGap) {
            SpotActionMenuView(menu: menu, frame: frame, onPress: { _ in }, onMove: { move(from: $0, to: $1, in: order) }, showsHandles: true, selection: { -1 })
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

    private func move(from: Int, to: Int, in order: ContextMenuOrder) {
        guard let ids = order.moved(from: from, to: to) else { return }
        model.orderActions(ids, of: order.type)
    }
}
