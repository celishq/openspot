import OpenspotCore
import SwiftUI

struct LibraryFilledTools<Content: ToolbarContent>: ToolbarContent {
    let model: SpotsModel
    let content: Content

    var body: some ToolbarContent {
        if model.library.fill != .light {
            content
        }
    }
}
