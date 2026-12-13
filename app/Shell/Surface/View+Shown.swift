import OpenspotCore
import SwiftUI

extension View {
    func spotShown(_ isShown: Bool) -> some View {
        opacity(isShown ? 1 : MotionTokens.hiddenOpacity)
    }
}
