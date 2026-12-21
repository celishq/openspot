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
            SettingsTable(selected: $selected, add: items?.new.map { $0.title.isEmpty ? "Add" : $0.title }, remove: items?.remove?.title, onAdd: { model.addItem(to: row) }) { run in
                guard let item = items?.items.first(where: { $0.run == run }) else { return }
                model.remove(item, from: row)
            } rows: {
                ForEach(items?.items ?? [], id: \.run) { line($0, side: SpotTokens.listIconSize).tag($0.run).selectionDisabled(!$0.isSelectable) }
            } empty: {
                if items == nil {
                    SettingsWaitMark()
                } else if items?.items.isEmpty == true {
                    Text("No \(row.title)").foregroundStyle(.secondary)
                }
            } field: {
                EmptyView()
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
    }}
