import OpenspotCore
import SwiftUI

extension SettingsView {
    var contextMenuPage: some View {
        let orders = model.contextMenuOrders
        let order = orders.first { $0.type == contextType } ?? orders.first
        return Group {
            title(of: .contextMenu)
            Picker("", selection: Binding(get: { order?.type ?? .file }, set: { contextType = $0 })) {
                ForEach(orders) { order in
                    Text(order.type.title).tag(order.type)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            if let order {
                group(order.sharedWith.map { "Same as \($0.title)" } ?? "Order") {
                    ForEach(order.actions) { action in
                        HStack(spacing: SpotTokens.settingsRowGap) {
                            titled(action.title, action.spot)
                            Spacer(minLength: SpotTokens.settingsTrailingGap)
                        }
                        .contextMenu {
                            Button("Move Up") { move(action, by: -1, in: order) }
                                .disabled(action.id == order.actions.first?.id)
                            Button("Move Down") { move(action, by: 1, in: order) }
                                .disabled(action.id == order.actions.last?.id)
                        }
                    }
                    .onMove { from, to in
                        var ids = order.actions.map(\.id)
                        ids.move(fromOffsets: from, toOffset: to)
                        model.orderActions(ids, of: order.type)
                    }
                }
                if order.isOwn {
                    Button("Reset Order") { model.resetActionOrder(of: order.type) }
                        .controlSize(.small)
                }
            }
        }
    }

    private func move(_ action: OrderedAction, by step: Int, in order: ContextMenuOrder) {
        var ids = order.actions.map(\.id)
        guard let from = ids.firstIndex(of: action.id), ids.indices.contains(from + step) else { return }
        ids.swapAt(from, from + step)
        model.orderActions(ids, of: order.type)
    }
}
