import OpenspotCore
import SwiftUI

struct SpotFieldLink: View {
    let model: SpotsModel
    let isFocused: Bool
    let lines: Int
    let width: CGFloat

    var body: some View {
        if let link = Self.shortened(in: model, isFocused: isFocused, lines: lines, width: width) {
            Text(link)
                .foregroundStyle(SpotTheme.ink)
                .lineLimit(lines)
                .truncationMode(.tail)
        }
    }

    static func shortened(in model: SpotsModel, isFocused: Bool, lines: Int, width: CGFloat) -> String? {
        guard !isFocused, model.isShown, !model.marksSlash, let link = model.searchLink else { return nil }
        let rows = SpotFieldLines.broken([link], width: width, font: SpotType.inputMeasure).joined().split(separator: "\n")
        return rows.count > lines ? link : nil
    }
}
