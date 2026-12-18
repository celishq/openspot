import OpenspotCore
import SwiftUI

struct HubScroll: ViewModifier {
    let hub: HubBook
    @State private var position = ScrollPosition()
    @State private var rest = ScrollRest()

    func body(content: Content) -> some View {
        content
            .scrollPosition($position)
            .environment(\.scrollRest, rest)
            .onScrollPhaseChange { _, phase, context in
                guard phase == .idle else { return rest.hold() }
                rest.stir()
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
