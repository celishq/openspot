import OpenspotCore
import SwiftUI

struct LibraryTabSwitch: View {
    let model: SpotsModel

    var body: some View {
        let shown = model.library.tab
        HStack(spacing: 0) {
            ForEach(LibraryTab.allCases, id: \.self) { tab in
                Label(tab.title, systemImage: tab.symbol)
                    .labelStyle(.titleAndIcon)
                    .padding(.vertical, SpotTokens.libraryRowPadding / 2)
                    .frame(maxWidth: .infinity)
                    .spotFill(isSolid: false, otherwise: tab == shown ? SpotTheme.ink.opacity(SpotTheme.control) : .clear, in: Capsule())
                    .contentShape(Capsule())
                    .onTapGesture { model.show(tab: tab) }
                    .accessibilityAddTraits(tab == shown ? [.isButton, .isSelected] : .isButton)
                    .help(tab.title)
            }
        }
        .padding(SpotTokens.libraryRowPadding / 2)
        .spotGlass(in: Capsule())
        .padding(SpotTokens.settingsAccountInset)
    }
}
