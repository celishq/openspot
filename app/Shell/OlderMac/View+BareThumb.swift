import SwiftUI

extension View {
    func spotBareThumb() -> some View {
        if #available(macOS 26.0, *) {
            return sliderThumbVisibility(.hidden)
        }
        return self
    }
}
