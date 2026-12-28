import OpenspotCore
import SwiftUI

struct FloatGlyph: View {
    let model: SpotsModel
    let entry: SpotsModel.Entry
    let run: SpotRun

    var body: some View {
        SpotGlyph(entry: entry)
            .modifier(SpotFileDragSource(items: run.list.shown, hasFiles: run.list.hasFiles, onDrop: { model.dragOut($0, of: entry.id) }))
    }
}
