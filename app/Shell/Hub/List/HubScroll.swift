import OpenspotCore
import SwiftUI

struct HubScroll: ViewModifier {
    let hub: HubBook
    @State private var position = ScrollPosition()

    func body(content: Content) -> some View {
        content
            .scrollPosition($position)
            .onScrollPhaseChange { _, phase, context in
                HubIconPictures.shared.scrolls(phase != .idle)
                guard phase == .idle else { return }
                hub.keep(listOffset: context.geometry.contentOffset.y + context.geometry.contentInsets.top)
            }
            .onChange(of: hub.listGoes, initial: true) { go(to: hub.listStart) }
    }

    private func go(to start: HubListStart) {
        switch start {
        case .top: position = ScrollPosition(edge: .top)
        case .offset(let y): position = ScrollPosition(y: y)
        case .row(let id): position = ScrollPosition(id: id, anchor: .center)
        }
    }
}
