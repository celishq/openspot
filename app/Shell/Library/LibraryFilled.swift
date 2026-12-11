import OpenspotCore
import SwiftUI

struct LibraryFilled<Content: View>: View {
    let model: SpotsModel
    @ViewBuilder let content: () -> Content

    var body: some View {
        if model.library.isFilled {
            content()
        } else {
            Color.clear
        }
    }
}
