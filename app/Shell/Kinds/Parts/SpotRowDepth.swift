import SwiftUI

struct SpotRowDepth: ViewModifier {
    let drag: SpotRowDrag
    let run: String

    func body(content: Content) -> some View {
        content.zIndex(drag.run == run ? 1 : 0)
    }
}
