import OpenspotCore
import SwiftUI

struct TableLine<Cell: View, Middle: View>: View {
    let table: ListTable
    let scroll: TableScroll?
    var alignment = VerticalAlignment.top
    @ViewBuilder let cell: (Int) -> Cell
    @ViewBuilder let middle: () -> Middle

    var body: some View {
        if table.scrolls {
            HStack(alignment: alignment, spacing: table.gap) {
                cell(0)
                middle()
                    .fixedSize(horizontal: true, vertical: false)
                    .modifier(TableShift(scroll: scroll))
                    .frame(width: table.middleRoom, alignment: .leading)
                    .modifier(TableFade(scroll: scroll))
                if table.isPinned { cell(table.columns.count - 1) }
            }
        } else {
            TableCells(table: table, alignment: alignment, cell: cell)
        }
    }
}

private struct TableShift: ViewModifier {
    let scroll: TableScroll?

    func body(content: Content) -> some View {
        content.offset(x: -(scroll?.shift ?? 0))
    }
}

private struct TableFade: ViewModifier {
    let scroll: TableScroll?

    func body(content: Content) -> some View {
        content.mask {
            HStack(spacing: 0) {
                edge(hides: scroll?.hidesBefore == true ? 1 : 0, from: .leading, to: .trailing)
                SpotTheme.mask
                edge(hides: scroll?.hidesAfter == true ? 1 : 0, from: .trailing, to: .leading)
            }
        }
    }

    private func edge(hides part: Double, from start: UnitPoint, to end: UnitPoint) -> some View {
        LinearGradient(colors: [SpotTheme.mask.opacity(1 - part), SpotTheme.mask], startPoint: start, endPoint: end)
            .frame(width: SpotTokens.tableFade)
    }
}
