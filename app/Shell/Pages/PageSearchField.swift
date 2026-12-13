import OpenspotCore
import SwiftUI

struct PageSearchField: View {
    let query: Binding<String>
    let isSearching: FocusState<Bool>.Binding
    let submit: (() -> Void)?

    var body: some View {
        HStack(spacing: SpotTokens.wordsTileGap) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
            TextField("Search", text: query)
                .textFieldStyle(.plain)
                .focused(isSearching)
                .onSubmit { submit?() }
        }
        .padding(.horizontal, SpotTokens.wordsTileGap * 2)
        .frame(height: SpotTokens.pageSearch)
        .background(.quaternary, in: Capsule())
    }
}
