import OpenspotCore
import SwiftUI

extension EnvironmentValues {
    @Entry var spotSearchTitle = ""
}

struct NodeSearch: View {
    let prompt: String?
    @Environment(\.spotViewPlace) private var place
    @Environment(\.spotSearchTitle) private var title

    var body: some View {
        SpotSheetSearchRow(word: prompt ?? SearchPrompt.word(for: title), query: query)
    }

    private var query: String {
        guard case .sheet = place.place else { return "" }
        return place.model?.searchText ?? ""
    }
}
