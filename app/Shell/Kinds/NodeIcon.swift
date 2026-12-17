import OpenspotCore
import SwiftUI

struct NodeIcon: View {
    let icon: Icon?
    let side: CGFloat
    var pulses = false
    var fits = false
    @Environment(\.spotIsShown) private var isShown
    @Environment(\.spotMoves) private var moves

    var body: some View {
        switch icon {
        case .symbol(let name) where fits:
            Image(systemName: name)
                .resizable()
                .scaledToFit()
        case .symbol(let name):
            Image(systemName: name)
                .symbolEffect(.breathe.pulse.byLayer, options: .repeating, isActive: pulses && isShown && moves)
        case .glyph(let text): Text(text)
        case let icon?: SpotItemIcon(icon: icon, size: side)
        case nil: EmptyView()
        }
    }
}
