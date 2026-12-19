import OpenspotCore
import SwiftUI

extension TimelineSpotLook {
    var colour: Color {
        SpotTheme.settingsSpot(id, symbol: symbol)
    }

    var shownSymbol: String {
        symbol ?? "square.stack"
    }
}
