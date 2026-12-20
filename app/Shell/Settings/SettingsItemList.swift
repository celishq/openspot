import OpenspotCore
import SwiftUI

struct SettingsItemList: View {
    let model: SpotsModel
    let row: SettingRow
    let items: SettingItems?
    @State private var pointed: String?

    var body: some View {
        if let items {
            ForEach(items.items, id: \.run) { line($0, remove: items.remove) }
            if let new = items.new {
                Button(new.title.isEmpty ? "Add…" : new.title) { model.addItem(to: row) }
            }
        } else {
            SettingsWaitMark()
        }
    }

    private func line(_ item: SpotItem, remove: CommandAction?) -> some View {
        HStack(spacing: SpotTokens.pageValueGap) {
            SpotItemIcon(icon: item.picture, size: SpotTokens.pageRowTile)
            VStack(alignment: .leading, spacing: SpotTokens.pageLineGap) {
                Text(item.title)
                    .lineLimit(1)
                if let detail = item.subtitle, !detail.isEmpty {
                    Text(detail)
                        .font(SpotType.pageLine)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: SpotTokens.pageTrailingGap)
            if item.isToggle {
                Toggle(item.title, isOn: Binding(get: { item.isOn }, set: { _ in model.flip(item, of: row) }))
                    .toggleStyle(.switch)
                    .labelsHidden()
                    .controlSize(.small)
            }
            if let remove {
                removeButton(item, remove, takesKey: pointed == item.run)
            }
        }
        .modifier(PointedRow(isPointed: { pointed == item.run }, point: { isOver in
            if isOver { pointed = item.run } else if pointed == item.run { pointed = nil }
        }))
    }

    @ViewBuilder
    private func removeButton(_ item: SpotItem, _ remove: CommandAction, takesKey: Bool) -> some View {
        let button = Button { model.remove(item, from: row) } label: {
            Image(systemName: "minus.circle")
                .foregroundStyle(.secondary)
        }
        .buttonStyle(.plain)
        .help("\(remove.title) \(item.title) (⌘⌫)")
        .accessibilityLabel("\(remove.title) \(item.title)")
        if takesKey {
            button.keyboardShortcut(.delete, modifiers: .command)
        } else {
            button
        }
    }
}
