import OpenspotCore
import SwiftUI

struct LibraryZoomBar: View {
    let model: SpotsModel
    @State private var dragged: CGFloat?

    var body: some View {
        let library = model.library
        let steps = LibraryZoom.allCases.compactMap(\.scale)
        let range = (steps.min() ?? 1)...(steps.max() ?? 1)
        HStack {
            Button("Fit") { model.zoomCanvas(.fit) }
                .buttonStyle(.borderless)
                .disabled(library.canvas.zoom == .fit)
            Slider(value: Binding(get: { dragged ?? min(max(library.scale, range.lowerBound), range.upperBound) }, set: { dragged = $0 }), in: range, step: steps.count > 1 ? steps[1] - steps[0] : 1) { isEditing in
                guard !isEditing, let value = dragged else { return }
                dragged = nil
                if let zoom = LibraryZoom.allCases.first(where: { $0.scale == value }) { model.zoomCanvas(zoom) }
            }
            .controlSize(.small)
            Text(library.canvas.zoom.name)
                .monospacedDigit()
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, SpotTokens.libraryMargin)
        .padding(.vertical, SpotTokens.libraryRowPadding)
    }
}
