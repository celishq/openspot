import OpenspotCore
import SwiftUI

struct ListCells: View {
    let table: ListTable
    let item: SpotItem
    let scroll: TableScroll?
    let failure: ItemFailureMark
    @Environment(\.spotViewPlace) private var place

    var body: some View {
        let wait = place.model?.waitLine.words(of: item.run)
        let status = table.scrolls && !table.isPinned ? 0 : table.columns.count - 1
        TableLine(table: table, scroll: scroll) { index in
            let column = table.columns[index]
            let isStatus = index == status && (wait != nil || failure.isShown)
            HStack(alignment: .top, spacing: 0) {
                if isStatus, let wait {
                    CellText(table: table, column: index, line: 0, words: wait)
                } else if isStatus {
                    if index == 0 { lines(at: index) }
                    failure
                } else {
                    lines(at: index)
                }
            }
            .frame(width: table.widths[index], alignment: column.isNumber || isStatus && index > 0 ? .trailing : .leading)
        } middle: {
            ListCanvas(table: table, item: item)
        }
    }

    private func lines(at index: Int) -> some View {
        let column = table.columns[index]
        return VStack(alignment: column.isNumber ? .trailing : .leading, spacing: 0) {
            ForEach(Array(column.lines(of: item).enumerated()), id: \.offset) { line, words in
                CellText(table: table, column: index, line: line, words: words)
            }
        }
    }
}
