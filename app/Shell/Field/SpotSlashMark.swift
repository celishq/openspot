import OpenspotCore
import SwiftUI

struct SpotSlashMark: View {
    let model: SpotsModel
    let lines: Int
    let width: CGFloat

    var body: some View {
        if let slash = model.searchPane.slash, model.marksSlash {
            let parts = SpotFieldLines.broken([slash.lead, "/\(slash.word)", slash.tail, hint], width: width, font: SpotType.inputMeasure)
            Text("\(Text(parts[0]))\(Text(parts[1]).foregroundStyle(SpotTheme.accent))\(Text(parts[2]))\(Text(parts[3]).foregroundStyle(SpotTheme.ink.opacity(SpotTheme.secondary)))")
                .foregroundStyle(SpotTheme.ink)
                .lineLimit(lines)
        }
    }

    private var hint: String {
        model.slashPlaceholder.map { " \($0)" } ?? ""
    }
}
