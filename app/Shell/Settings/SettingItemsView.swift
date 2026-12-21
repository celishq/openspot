import OpenspotCore
import SwiftUI

struct SettingItemsView: View {
    let model: SpotsModel
    let row: SettingRow
    let items: SettingItems?
    @State private var selected: String?

    var body: some View {
        if let items, items.new == nil, items.remove == nil {
            description
            ForEach(items.items, id: \.run) { line($0, side: SpotTokens.pageRowTile) }
        } else {
            table
        }
    }

    @ViewBuilder
    private var description: some View {
        if let detail = row.detail, !detail.isEmpty {
            Text(detail)
                .font(SpotType.pageLine)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
    }

    private var table: some View {
        VStack(alignment: .leading, spacing: SpotTokens.pageTrailingGap) {
            description
            VStack(alignment: .leading, spacing: 0) {
                List(selection: $selected) {
                    ForEach(items?.items ?? [], id: \.run) { line($0, side: SpotTokens.listIconSize).tag($0.run).selectionDisabled(!$0.isSelectable) }
                }
                .listStyle(.bordered(alternatesRowBackgrounds: true))
                .frame(height: SpotTokens.pageTableHeight)
                .overlay {
                    if items == nil {
                        SettingsWaitMark()
                    } else if items?.items.isEmpty == true {
                        Text("No \(row.title)").foregroundStyle(.secondary)
                    }
                }
                if let items {
                    buttons(items)
                }
            }
        }
    }

    private func line(_ item: SpotItem, side: CGFloat) -> some View {
        HStack(spacing: SpotTokens.pageTrailingGap) {
            if item.picture != nil {
                SpotItemIcon(icon: item.picture, size: side)
            }
            VStack(alignment: .leading, spacing: SpotTokens.pageLineGap) {
                Text(item.title)
                    .lineLimit(1)
                if let detail = item.subtitle, !detail.isEmpty {
                    Text(detail)
                        .font(SpotType.pageLine)
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
            }
            Spacer(minLength: SpotTokens.pageTrailingGap)
            if item.isToggle {
                Toggle(item.title, isOn: Binding(get: { item.isOn }, set: { _ in model.flip(item, of: row) }))
                    .toggleStyle(.switch)
                    .labelsHidden()
                    .controlSize(.mini)
            }
        }
    }

    private func buttons(_ items: SettingItems) -> some View {
        HStack(spacing: 0) {
            if let new = items.new {
                Button { model.addItem(to: row) } label: {
                    Image(systemName: "plus").frame(width: SpotTokens.pageTableButton, height: SpotTokens.pageTableButton)
                }
                .help(new.title.isEmpty ? "Add" : new.title)
                .accessibilityLabel(new.title.isEmpty ? "Add" : new.title)
                Divider().frame(height: SpotTokens.pageTableButton)
            }
            if let remove = items.remove {
                let item = items.items.first { $0.run == selected }
                Button {
                    guard let item else { return }
                    selected = nil
                    model.remove(item, from: row)
                } label: {
                    Image(systemName: "minus").frame(width: SpotTokens.pageTableButton, height: SpotTokens.pageTableButton)
                }
                .disabled(item == nil)
                .keyboardShortcut(.delete, modifiers: .command)
                .help("\(remove.title) (⌘⌫)")
                .accessibilityLabel(remove.title)
            }
        }
        .buttonStyle(.borderless)
    }
}
