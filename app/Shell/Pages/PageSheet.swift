import OpenspotCore
import SwiftUI

struct PageSheet<Sheet: View>: ViewModifier {
    @Binding var isPresented: Bool
    @ViewBuilder let sheet: () -> Sheet

    func body(content: Content) -> some View {
        content.overlay {
            if isPresented {
                ZStack {
                    SpotTheme.arrangeCover
                        .contentShape(Rectangle())
                        .onTapGesture { isPresented = false }
                    sheet()
                        .background(SpotTheme.window, in: SpotRoundShape(radius: SpotTokens.arrangeRegionRadius))
                        .clipShape(SpotRoundShape(radius: SpotTokens.arrangeRegionRadius))
                }
                .transition(.opacity)
            }
        }
    }
}

extension View {
    func pageSheet<Sheet: View>(isPresented: Binding<Bool>, @ViewBuilder sheet: @escaping () -> Sheet) -> some View {
        modifier(PageSheet(isPresented: isPresented, sheet: sheet))
    }
}
