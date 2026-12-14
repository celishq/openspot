import OpenspotCore
import SwiftUI

struct PlaceHover: ViewModifier {
    let model: SpotsModel
    let rows: PlaceRows
    @State private var pending: Task<Void, Never>?

    func body(content: Content) -> some View {
        content.onContinuousHover(coordinateSpace: .named(SettingsView.placesSpace)) { [model, rows] phase in
            pending?.cancel()
            guard case .active(let point) = phase, let place = rows.place(at: point.y), place != model.hub.session.pointedRow else { return }
            guard model.hub.session.pointedRow == nil else { return model.previewPlace(place) }
            pending = Task { @MainActor in
                try? await Task.sleep(for: .seconds(MotionTokens.hoverIntent))
                if !Task.isCancelled { model.previewPlace(place) }
            }
        }
    }
}
