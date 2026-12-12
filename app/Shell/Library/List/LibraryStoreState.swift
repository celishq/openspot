import OpenspotCore
import SwiftUI

struct LibraryStoreState: View {
    let model: SpotsModel
    let state: StoreState

    var body: some View {
        if state == .empty {
            VStack(spacing: SpotTokens.settingsHeroGap) {
                Image(systemName: "storefront")
                    .font(SpotType.settingsEmptySymbol)
                    .foregroundStyle(.secondary)
                    .padding(.bottom, SpotTokens.settingsHeroGap)
                Text("No Spots Yet")
                    .font(SpotType.settingsGroup)
                Text("To find more spots, add another store.")
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
                    .lineLimit(3)
                    .fixedSize(horizontal: false, vertical: true)
                Button("Manage Stores…") { model.openSettingsPage(.top(.developer)) }
                    .padding(.top, SpotTokens.settingsHeroGap)
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, SpotTokens.settingsEmptyPadding)
        } else {
            HStack(spacing: SpotTokens.libraryRowPadding) {
                if state == .loading {
                    SettingsWaitMark()
                        .frame(width: SpotTokens.libraryListIcon)
                        .accessibilityLabel("Loading")
                } else if let line = state.line {
                    Text(line)
                        .foregroundStyle(.secondary)
                        .lineLimit(2)
                        .fixedSize(horizontal: false, vertical: true)
                }
                Spacer(minLength: 0)
            }
            .frame(minHeight: SpotTokens.libraryListRow)
        }
    }
}
