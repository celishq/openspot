import OpenspotCore
import SwiftUI

struct ListTitles: View {
    let table: ListTable
    let sort: ListSort?
    let asked: ListSort?
    let onSort: (String) -> Void

    var body: some View {
        HStack(spacing: SpotTokens.tableColumnGap) {
            ForEach(Array(table.columns.enumerated()), id: \.element.key) { index, column in
                Group {
                    if sort == nil { title(of: column) } else { press(on: column) }
                }
                .frame(width: table.widths[index], alignment: column.isNumber ? .trailing : .leading)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, SpotTokens.padding)
        .frame(height: SpotTokens.tableTitles)
    }

    private func press(on column: ListColumn) -> some View {
        Button { onSort(column.key) } label: { title(of: column).contentShape(Rectangle()) }
            .buttonStyle(.plain)
            .accessibilityLabel("Sort by \(column.title)")
            .accessibilityValue(shown(on: column).map { $0.isDown ? "Descending" : "Ascending" } ?? "")
    }

    private func shown(on column: ListColumn) -> ListSort? {
        let shown = asked ?? sort
        return shown?.key == column.key ? shown : nil
    }

    private func title(of column: ListColumn) -> some View {
        let shown = shown(on: column)
        return Text(shown.map { "\(column.title) \($0.arrow)" } ?? column.title)
            .font(SpotType.detail.weight(.semibold))
            .foregroundStyle(shown != nil && shown == sort ? AnyShapeStyle(SpotTheme.ink) : SpotTheme.glassSecondary)
            .lineLimit(1)
    }
}
