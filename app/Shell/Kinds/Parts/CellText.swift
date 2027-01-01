import OpenspotCore
import SwiftUI

struct CellText: View {
    let table: ListTable
    let column: Int
    let line: Int
    let words: String

    var body: some View {
        text
            .lineLimit(1)
            .opacity(strength)
            .frame(height: SpotTokens.tableLine)
    }

    var text: Text {
        let font = table.isTight ? SpotType.tightCell : SpotType.body
        return Text(words)
            .font(table.columns[column].isNumber ? font.monospacedDigit() : font)
            .foregroundStyle(table.isLead(column) && (column > 0 || line == 0) ? AnyShapeStyle(SpotTheme.ink) : AnyShapeStyle(SpotTheme.glassSecondary))
    }

    var strength: Double {
        table.columns[column].isNumber && words.contains(where: \.isNumber) && !words.contains { $0.isNumber && $0 != "0" } ? SpotTokens.tableZero : 1
    }
}
