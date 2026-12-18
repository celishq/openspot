import OpenspotCore
import SwiftUI

struct HubListHover: ViewModifier {
    let model: SpotsModel
    @State private var hovered: String?
    @State private var isScrolling = false

    func body(content: Content) -> some View {
        content
            .onScrollPhaseChange { _, phase in
                let next = phase != .idle
                guard next != isScrolling else { return }
                isScrolling = next
                if next { hovered = nil }
            }
            .onContinuousHover(coordinateSpace: .global) { phase in
                guard !isScrolling else { return }
                let id: String? = if case .active(let point) = phase { model.hubRow(atWindow: point) } else { nil }
                if id != hovered { hovered = id }
            }
            .task(id: hovered) {
                guard let hovered, (try? await Task.sleep(for: SpotTokens.storeFetchRest)) != nil else { return }
                model.fetchStoreSpot(hovered)
            }
    }
}
