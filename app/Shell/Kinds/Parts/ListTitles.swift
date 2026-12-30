import OpenspotCore
import SwiftUI

struct ListTitles: View {
    let table: ListTable
    let columns: ListColumns?
    let asked: ListSort?
    let onSort: (String) -> Void

    var body: some View {
        HStack(spacing: SpotTokens.tableColumnGap) {
            ForEach(Array(table.columns.enumerated()), id: \.element.key) { index, column in
                Group {
                    if columns?.sort == nil { title(of: column) } else { press(on: column) }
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
            .accessibilityValue(sort(on: column).map { $0.isDown ? "Descending" : "Ascending" } ?? "")
    }

    private func sort(on column: ListColumn) -> ListSort? {
        let sort = asked ?? columns?.sort
        return sort?.key == column.key ? sort : nil
    }

    private func title(of column: ListColumn) -> some View {
        let sort = sort(on: column)
        let isSorted = sort != nil && sort == columns?.sort
        return Text(sort.map { "\(column.title) \($0.isDown ? "↓" : "↑")" } ?? column.title)
            .font(SpotType.detail.weight(.semibold))
            .foregroundStyle(isSorted ? AnyShapeStyle(SpotTheme.ink) : SpotTheme.glassSecondary)
            .lineLimit(1)
    }
}
