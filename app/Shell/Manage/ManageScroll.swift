import OpenspotCore
import SwiftUI

struct ManageScroll: ViewModifier {
    let manage: ManageBook
    @State private var position = ScrollPosition()

    func body(content: Content) -> some View {
        content
            .scrollPosition($position)
            .onScrollPhaseChange { _, phase, context in
                guard phase == .idle else { return }
                manage.keep(listOffset: context.geometry.contentOffset.y)
            }
            .onChange(of: manage.listStart, initial: true) { _, start in go(to: start) }
            .onChange(of: manage.tab) { go(to: manage.listStart) }
    }

    private func go(to start: ManageListStart) {
        switch start {
        case .top: position = ScrollPosition(edge: .top)
        case .offset(let y): position = ScrollPosition(y: y)
        case .row(let id): position = ScrollPosition(id: id, anchor: .center)
        }
    }
}
