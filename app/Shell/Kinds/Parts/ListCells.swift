import OpenspotCore
import SwiftUI

struct ListCells: View {
    let table: ListTable
    let item: SpotItem

    var body: some View {
        HStack(spacing: SpotTokens.tableColumnGap) {
            ForEach(Array(table.columns.enumerated()), id: \.element.key) { index, column in
                Text(column.text(of: item))
                    .font(column.isNumber ? SpotType.body.monospacedDigit() : SpotType.body)
                    .foregroundStyle(table.isLead(index) ? AnyShapeStyle(SpotTheme.ink) : SpotTheme.glassSecondary)
                    .lineLimit(1)
                    .frame(width: table.widths[index], alignment: column.isNumber ? .trailing : .leading)
            }
        }
    }
}
