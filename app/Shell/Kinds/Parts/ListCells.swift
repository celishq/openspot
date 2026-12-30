import OpenspotCore
import SwiftUI

struct ListCells: View {
    let table: ListTable
    let item: SpotItem
    let failure: ItemFailureMark
    @Environment(\.spotViewPlace) private var place

    var body: some View {
        let wait = place.model?.waitLine.words(of: item.run)
        HStack(spacing: SpotTokens.tableColumnGap) {
            ForEach(Array(table.columns.enumerated()), id: \.element.key) { index, column in
                let isStatus = index == table.columns.count - 1 && (wait != nil || failure.isShown)
                Group {
                    if isStatus, let wait { text(wait, of: column, isLead: true) } else if isStatus { failure } else { text(column.text(of: item), of: column, isLead: table.isLead(index)) }
                }
                .frame(width: table.widths[index], alignment: column.isNumber || isStatus ? .trailing : .leading)
            }
        }
    }

    private func text(_ words: String, of column: ListColumn, isLead: Bool) -> some View {
        Text(words)
            .font(column.isNumber ? SpotType.body.monospacedDigit() : SpotType.body)
            .foregroundStyle(isLead ? AnyShapeStyle(SpotTheme.ink) : SpotTheme.glassSecondary)
            .lineLimit(1)
    }
}
