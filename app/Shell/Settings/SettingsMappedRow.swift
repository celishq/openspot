import OpenspotCore
import SwiftUI

struct SettingsMappedRow: ViewModifier {
    let item: String
    let keyboard: KeyboardFocus

    func body(content: Content) -> some View {
        content
            .padding(SpotTokens.pageRowInset)
            .background { SpotTheme.ink.opacity(SpotTheme.hover).spotShown(keyboard.row == item) }
            .padding(.vertical, SpotTokens.pageRowDivider)
            .contentShape(Rectangle())
            .onHover { [item, keyboard] isOver in
                if isOver { keyboard.enter(row: item) } else { keyboard.leave(row: item) }
            }
            .padding(.vertical, -SpotTokens.pageRowDivider)
            .padding(-SpotTokens.pageRowInset)
    }
}
