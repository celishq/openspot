import OpenspotCore
import SwiftUI

struct SettingsContextMenu: View {
    let model: SpotsModel
    let orders: [ContextMenuOrder]
    let look: ListedTheme?
    let wallpaper: CGImage?
    @Binding var type: Thing.ContentType

    var body: some View {
        if let order = orders.first(where: { $0.type == type }) ?? orders.first {
            Section {} header: {
                VStack(spacing: SpotTokens.pageTileGap) {
                    picker(shown: order.type)
                    stage(of: order)
                    footer(of: order)
                }
                .textCase(nil)
                .foregroundStyle(.primary)
            }
        }
    }

    @ViewBuilder
    private func picker(shown: Thing.ContentType) -> some View {
        let choice = Binding(get: { shown }, set: { type = $0 })
        if orders.count <= SpotTokens.settingsTypeSegments {
            SpotSegments("Kind", selection: choice, options: orders.map { ($0.type.title, $0.type) })
                .fixedSize()
        } else {
            Picker("Kind", selection: choice) {
                ForEach(orders) { Label($0.type.title, systemImage: $0.type.symbol).tag($0.type) }
            }
            .labelsHidden()
            .fixedSize()
        }
    }

    private func stage(of order: ContextMenuOrder) -> some View {
        let menu = ActionMenu.preview(of: order)
        let height = SpotTokens.menuHeight(rows: menu.fullLines)
        let frame = ActionMenuFrame(item: .zero, height: height, bounds: CGRect(x: 0, y: 0, width: SpotTokens.menuWidth, height: height))
        return SettingsStage(look: look, wallpaper: wallpaper, height: height + SpotTokens.settingsMenuItem + SpotTokens.settingsMenuStagePadding * 2 + SpotTokens.settingsLookWords) { _ in
            VStack(alignment: .leading, spacing: SpotTokens.settingsLookWords) {
                item(order.type)
                SpotActionMenuView(menu: menu, frame: frame, onPress: { _ in }, onMove: { move(from: $0, to: $1, in: order) }, showsHandles: true, selection: { -1 })
                    .id(order.type)
                    .background(Color.clear.spotGlass(in: SpotRoundShape(radius: SpotActionMenuView.radius)))
            }
        }
    }

    private func item(_ type: Thing.ContentType) -> some View {
        HStack(spacing: SpotTokens.settingsLookWords) {
            Image(systemName: type.symbol)
            Text(type.example)
                .lineLimit(1)
        }
        .font(SpotType.settingsLine)
        .padding(.horizontal, SpotTokens.settingsMenuItemPadding)
        .frame(height: SpotTokens.settingsMenuItem)
        .background(Color.clear.spotGlass(in: Capsule()))
        .accessibilityLabel("\(type.title), such as \(type.example)")
    }

    private func footer(of order: ContextMenuOrder) -> some View {
        let line = order.sharedWith.map { "Same order as \($0.title) until you change it. " } ?? ""
        return HStack(alignment: .firstTextBaseline, spacing: SpotTokens.settingsValueGap) {
            Text("\(line)Drag an action to move it.")
                .font(SpotType.settingsLine)
                .foregroundStyle(.secondary)
                .lineLimit(SpotTokens.settingsMenuFooterLines, reservesSpace: true)
            Spacer(minLength: SpotTokens.settingsTrailingGap)
            Button("Reset Order") { model.resetActionOrder(of: order.type) }
                .controlSize(.small)
                .disabled(!order.isOwn)
        }
    }

    private func move(from: Int, to: Int, in order: ContextMenuOrder) {
        guard let ids = order.moved(from: from, to: to) else { return }
        model.orderActions(ids, of: order.type)
    }
}
