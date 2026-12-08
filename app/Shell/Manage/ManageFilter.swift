import OpenspotCore
import SwiftUI

struct ManageFilter: View {
    let model: SpotsModel

    var body: some View {
        let manage = model.manage
        HStack(spacing: 0) {
            ForEach(manage.places, id: \.self) { place in
                ManageIconButton(title: place.title, symbol: place.symbol, isOn: place == manage.place, count: place.isAlert ? manage.items(of: place).count : 0) {
                    model.open(place: place)
                }
            }
        }
        .padding(SpotTokens.manageRowGap)
        .background(SpotTheme.ink.opacity(SpotTheme.fill), in: Capsule())
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, SpotTokens.manageRowPadding)
        .padding(.vertical, SpotTokens.manageRowPadding)
    }
}
