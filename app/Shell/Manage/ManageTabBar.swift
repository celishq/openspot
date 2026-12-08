import OpenspotCore
import SwiftUI

struct ManageTabBar: View {
    let model: SpotsModel

    var body: some View {
        let tab = model.manage.tab
        HStack(spacing: 0) {
            ForEach(ManageTab.allCases, id: \.self) { next in
                ManageIconButton(title: next.title, symbol: next.symbol, isOn: next == tab) {
                    model.show(tab: next)
                }
            }
        }
        .padding(SpotTokens.manageRowGap)
        .background(SpotTheme.ink.opacity(SpotTheme.fill), in: Capsule())
        .frame(maxWidth: .infinity)
        .padding(.vertical, SpotTokens.manageRowPadding)
    }
}
