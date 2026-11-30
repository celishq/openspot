import OpenspotCore
import SwiftUI

struct StoreFact: View {
    let text: String
    let symbol: String

    var body: some View {
        Label {
            Text(text)
        } icon: {
            Image(systemName: symbol)
                .foregroundStyle(.secondary)
                .frame(width: SpotTokens.storeMarkerWidth)
        }
    }
}
