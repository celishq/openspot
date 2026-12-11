import OpenspotCore
import SwiftUI

struct LibraryFilledTools<Content: ToolbarContent>: ToolbarContent {
    let model: SpotsModel
    @ToolbarContentBuilder let content: () -> Content

    var body: some ToolbarContent {
        if model.library.isFilled {
            content()
        }
    }
}
