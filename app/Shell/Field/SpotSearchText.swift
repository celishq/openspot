import OpenspotCore
import SwiftUI

struct SpotSearchText: View {
    let model: SpotsModel
    let isFocused: Bool
    let sheetWord: String?
    let lines: Int
    let width: CGFloat

    var body: some View {
        let isShortened = SpotFieldLink.shortened(in: model, isFocused: isFocused, lines: lines, width: width) != nil
        TextField("\(SearchPrompt.verb) \(sheetWord ?? SearchPrompt.panel)", text: Binding(get: { model.searchText }, set: { model.search($0) }), prompt: Text(""), axis: .vertical)
            .lineLimit(1...lines)
            .foregroundStyle(model.marksSlash || isShortened ? SpotColor.clear : SpotTheme.ink)
    }
}
