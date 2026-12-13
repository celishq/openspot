import OpenspotCore
import SwiftUI

struct SpotSearchText: View {
    let model: SpotsModel
    let sheetWord: String?
    let lines: Int

    var body: some View {
        TextField("\(SearchPrompt.verb) \(sheetWord ?? SearchPrompt.panel)", text: Binding(get: { model.searchText }, set: { model.search($0) }), prompt: Text(""), axis: .vertical)
            .lineLimit(1...lines)
            .foregroundStyle(model.marksSlash ? SpotColor.clear : SpotTheme.ink)
    }
}
