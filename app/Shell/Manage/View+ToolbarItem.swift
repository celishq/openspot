import OpenspotCore
import SwiftUI

extension View {
    func toolbarItemLeast() -> some View {
        frame(minWidth: SpotTokens.manageFilterIcon, minHeight: SpotTokens.manageFilterIcon)
            .fixedSize()
    }
}
