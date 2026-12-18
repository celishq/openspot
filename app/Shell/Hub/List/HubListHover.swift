import OpenspotCore
import SwiftUI

struct HubListHover: ViewModifier {
    let model: SpotsModel
    @State private var hovered: String?
    @Environment(\.scrollRest) private var rest

    func body(content: Content) -> some View {
        content
            .onContinuousHover(coordinateSpace: .global) { phase in
                guard rest?.isStill ?? true else {
                    if hovered != nil { hovered = nil }
                    return
                }
                let id: String? = if case .active(let point) = phase { model.hubRow(atWindow: point) } else { nil }
                if id != hovered { hovered = id }
            }
            .task(id: hovered) {
                guard let hovered, (try? await Task.sleep(for: SpotTokens.storeFetchRest)) != nil else { return }
                model.fetchStoreSpot(hovered)
            }
    }
}
