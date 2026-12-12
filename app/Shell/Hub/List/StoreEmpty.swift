import OpenspotCore
import SwiftUI

struct StoreEmpty: View {
    let model: SpotsModel

    var body: some View {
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
    }
}
