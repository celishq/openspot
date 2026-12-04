import OpenspotCore
import SwiftUI

struct WindowSpan: ViewModifier {
    let panel: OpenspotCore.PanelLayout

    func body(content: Content) -> some View {
        content
            .frame(width: panel.windowWidth, height: SpotTokens.windowHeight, alignment: .topLeading)
    }
}
