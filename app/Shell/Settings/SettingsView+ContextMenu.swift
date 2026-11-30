import OpenspotCore
import SwiftUI

extension SettingsView {
    var contextMenuPage: some View {
        let types = model.contextMenuTypes()
        let type = types.contains(contextType) ? contextType : types.first ?? .file
        let actions = model.contextMenuActions(of: type)
        return Group {
            title(of: .contextMenu)
            Picker("", selection: Binding(get: { type }, set: { contextType = $0 })) {
                ForEach(types, id: \.self) { type in
                    Text(type.title).tag(type)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            group(model.sharedOrder(of: type).map { "Same as \($0.title)" } ?? "Order") {
                ForEach(actions) { action in
                    HStack(spacing: SpotTokens.settingsRowGap) {
                        titled(action.title, action.spot)
                        Spacer(minLength: SpotTokens.settingsTrailingGap)
                    }
                    .contextMenu {
                        Button("Move Up") { move(action, by: -1, in: actions, of: type) }
                            .disabled(action.id == actions.first?.id)
                        Button("Move Down") { move(action, by: 1, in: actions, of: type) }
                            .disabled(action.id == actions.last?.id)
                    }
                }
                .onMove { from, to in
                    var ids = actions.map(\.id)
                    ids.move(fromOffsets: from, toOffset: to)
                    model.orderActions(ids, of: type)
                }
            }
            if model.ownsOrder(of: type) {
                Button("Reset Order") { model.resetActionOrder(of: type) }
                    .controlSize(.small)
            }
        }
    }

    private func move(_ action: OrderedAction, by step: Int, in actions: [OrderedAction], of type: Subject.ContentType) {
        var ids = actions.map(\.id)
        guard let from = ids.firstIndex(of: action.id), ids.indices.contains(from + step) else { return }
        ids.swapAt(from, from + step)
        model.orderActions(ids, of: type)
    }
}
