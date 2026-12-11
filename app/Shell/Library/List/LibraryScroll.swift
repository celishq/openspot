import OpenspotCore
import SwiftUI

struct LibraryScroll: ViewModifier {
    let library: LibraryBook
    @State private var position = ScrollPosition()

    func body(content: Content) -> some View {
        content
            .scrollPosition($position)
            .onScrollPhaseChange { _, phase, context in
                guard phase == .idle else { return }
                library.keep(listOffset: context.geometry.contentOffset.y)
            }
            .onChange(of: library.listGoes) { go(to: library.listStart) }
            .onAppear { if library.listStart != .top { go(to: library.listStart) } }
    }

    private func go(to start: LibraryListStart) {
        switch start {
        case .top: position = ScrollPosition(edge: .top)
        case .offset(let y): position = ScrollPosition(y: y)
        case .row(let id): position = ScrollPosition(id: id, anchor: .center)
        }
    }
}
