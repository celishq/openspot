import OpenspotCore
import SwiftUI

struct WindowSpan: ViewModifier {
    let panel: OpenspotCore.PanelLayout
    var height = SpotTokens.windowHeight

    func body(content: Content) -> some View {
        content
            .frame(width: panel.windowWidth, height: height, alignment: .topLeading)
    }
}
