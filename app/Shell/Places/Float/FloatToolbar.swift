import OpenspotCore
import SwiftUI

struct FloatToolbar: ToolbarContent {
    let model: SpotsModel
    let entry: SpotsModel.Entry
    let run: SpotRun

    var body: some ToolbarContent {
        if run.list.hasFiles {
            ToolbarItem(placement: .navigation) {
                FloatGlyph(model: model, entry: entry, run: run)
            }
            .bare()
        }
    }
}
