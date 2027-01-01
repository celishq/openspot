import OpenspotCore
import SwiftUI

struct ListTitles: View {
    let table: ListTable
    let scroll: TableScroll?
    let sort: ListSort?
    let asked: ListSort?
    let onSort: (String) -> Void

    var body: some View {
        TableLine(table: table, scroll: scroll, alignment: .bottom, cell: cell) {
            TableCells(table: table, alignment: .bottom, cell: cell)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, SpotTokens.padding)
        .frame(height: table.titles, alignment: .bottom)
    }

    private func cell(_ index: Int) -> some View {
        let column = table.columns[index]
        return Group {
            if sort == nil { title(of: column) } else { press(on: column) }
        }
        .frame(width: table.widths[index], alignment: column.isNumber ? .trailing : .leading)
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
            .multilineTextAlignment(column.isNumber ? .trailing : .leading)
            .lineLimit(table.isTight ? 2 : 1)
    }
}
