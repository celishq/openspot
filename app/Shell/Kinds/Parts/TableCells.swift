import OpenspotCore
import SwiftUI

struct TableCells<Cell: View>: View {
    let table: ListTable
    let alignment: VerticalAlignment
    @ViewBuilder let cell: (Int) -> Cell

    var body: some View {
        HStack(alignment: alignment, spacing: table.gap) {
            ForEach(table.middle, id: \.self) { cell($0) }
        }
    }
}
