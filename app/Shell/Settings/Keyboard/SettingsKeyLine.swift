import OpenspotCore
import SwiftUI

struct SettingsKeyLine: View {
    let map: ShortcutMap
    let layer: Shortcut.Modifiers
    let book: SettingsBook

    var body: some View {
        HStack(alignment: .center, spacing: SpotTokens.pageLookWords) {
            if let key = book.keyboard.key.flatMap(Keyboard.mac.key) {
                let use = map.use(of: key, in: layer)
                if let owner = use.owner {
                    SettingsKeyIcon(row: owner, spot: book.spots.standing(owner.spot)?.spot)
                }
                Text("\(Text(use.label).foregroundStyle(.primary)) \(use.words)")
            } else {
                Text("To see other shortcuts, click or hold ⌃, ⌥, ⇧ or ⌘.")
            }
        }
        .font(SpotType.pageLine)
        .foregroundStyle(.secondary)
        .lineLimit(2)
        .frame(minHeight: SpotTokens.pageKeyLineHeight, alignment: .topLeading)
        .accessibilityHidden(true)
    }
}
