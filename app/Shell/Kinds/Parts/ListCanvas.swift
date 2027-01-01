import OpenspotCore
import SwiftUI

struct ListCanvas: View {
    let table: ListTable
    let item: SpotItem

    var body: some View {
        Canvas { context, _ in
            var left: CGFloat = 0
            for index in table.middle {
                let column = table.columns[index]
                let width = table.widths[index]
                for (line, words) in column.lines(of: item).enumerated() where !words.isEmpty {
                    let cell = CellText(table: table, column: index, line: line, words: words)
                    let text = context.resolve(cell.text)
                    let size = text.measure(in: CGSize(width: width, height: SpotTokens.tableLine))
                    let x = column.isNumber ? left + width - size.width : left
                    context.opacity = cell.strength
                    context.draw(text, in: CGRect(x: x, y: CGFloat(line) * SpotTokens.tableLine + (SpotTokens.tableLine - size.height) / 2, width: size.width, height: size.height))
                }
                left += width + table.gap
            }
        }
        .frame(width: table.middleRoom + table.overflow, height: table.height(of: item.run))
        .accessibilityElement()
        .accessibilityLabel(words)
    }

    private var words: String {
        table.middle.compactMap { index in
            let column = table.columns[index]
            let text = column.lines(of: item).filter { !$0.isEmpty }.joined(separator: ", ")
            return text.isEmpty ? nil : "\(column.title) \(text)"
        }.joined(separator: ", ")
    }
}
