import OpenspotCore
import SwiftUI

struct StoreEmpty: View {
    let model: SpotsModel

    var body: some View {
        VStack(spacing: SpotTokens.pageHeroGap) {
            Image(systemName: "storefront")
                .font(SpotType.pageEmptySymbol)
                .foregroundStyle(.secondary)
                .padding(.bottom, SpotTokens.pageHeroGap)
            Text("No Spots Yet")
                .font(SpotType.pageGroup)
            Text("To find more spots, add another store.")
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .lineLimit(3)
                .fixedSize(horizontal: false, vertical: true)
            Button("Manage Stores…") { model.openSettingsPage(.top(.developer)) }
                .padding(.top, SpotTokens.pageHeroGap)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, SpotTokens.pageEmptyPadding)
    }
}
