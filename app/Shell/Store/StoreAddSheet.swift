import OpenspotCore
import SwiftUI

struct StoreAddSheet: View {
    let store: Store
    @Binding var isShown: Bool
    @State private var kind: StoreAddKind?
    private let link: String

    init(store: Store, isShown: Binding<Bool>, kind: StoreAddKind? = nil, link: String = "") {
        self.store = store
        _isShown = isShown
        _kind = State(initialValue: kind)
        self.link = link
    }

    var body: some View {
        switch kind {
        case nil: choice
        case .folder: StoreFolderForm(store: store, isShown: $isShown) { kind = nil }
        case .github: StoreLinkForm(store: store, isShown: $isShown, link: link) { kind = nil }
        }
    }

    private var choice: some View {
        StoreSheet(title: "Add a store", line: "Where do its spots come from? Openspot lists them beside your own.") {
            VStack(alignment: .leading, spacing: SpotTokens.settingsRowGap) {
                ForEach(StoreAddKind.allCases, id: \.self) { kind in
                    Button { self.kind = kind } label: { row(kind) }
                        .buttonStyle(.plain)
                }
            }
        } buttons: {
            Spacer(minLength: 0)
            Button("Cancel") { isShown = false }
                .keyboardShortcut(.cancelAction)
        }
    }

    private func row(_ kind: StoreAddKind) -> some View {
        HStack(spacing: SpotTokens.settingsValueGap) {
            SettingsTile(symbol: kind.symbol, color: SpotTheme.store(kind), side: SpotTokens.settingsSectionTile)
            VStack(alignment: .leading) {
                Text(kind.title)
                Text(kind.detail)
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            Image(systemName: "chevron.right")
                .foregroundStyle(.tertiary)
        }
        .contentShape(Rectangle())
    }
}
