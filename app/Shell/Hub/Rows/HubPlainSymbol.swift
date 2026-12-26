import SwiftUI

struct HubPlainSymbol: View {
    let symbol: String
    let side: CGFloat
    @Environment(\.appearsActive) private var isActive

    var body: some View {
        Image(systemName: symbol)
            .imageScale(.large)
            .foregroundStyle(isActive ? .primary : .secondary)
            .frame(width: side, height: side)
    }
}
