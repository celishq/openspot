import OpenspotCore
import SwiftUI

struct LibraryToolbarFade: ViewModifier {
    func body(content: Content) -> some View {
        content.mask {
            VStack(spacing: 0) {
                LinearGradient(colors: [SpotTheme.mask.opacity(0), SpotTheme.mask], startPoint: .top, endPoint: .bottom)
                    .frame(height: SpotTokens.libraryToolbar)
                SpotTheme.mask
            }
            .ignoresSafeArea()
        }
    }
}
