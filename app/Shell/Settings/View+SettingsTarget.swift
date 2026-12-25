import OpenspotCore
import SwiftUI

extension View {
    func settingsTarget(_ item: String, of book: SettingsBook) -> some View {
        background {
            if book.target == item {
                Color.accentColor.opacity(SpotTheme.settingsTarget).padding(-SpotTokens.pageRowInset)
            }
        }
        .id(item)
    }
}
