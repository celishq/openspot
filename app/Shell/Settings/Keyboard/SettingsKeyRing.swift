import OpenspotCore
import SwiftUI

struct SettingsKeyRing: View {
    let key: KeyboardKey
    let map: ShortcutMap
    let keyboard: KeyboardFocus

    var body: some View {
        let isLit = keyboard.lights(key, in: map)
        if isLit || keyboard.key == key.id {
            SpotRoundShape(radius: SpotTokens.pageKeyRadius)
                .strokeBorder(isLit ? Color.accentColor : Color.primary.opacity(SpotTheme.settingsPointedRing), lineWidth: isLit ? SpotTokens.pageKeyRing : SpotTokens.pageRim)
        }
    }
}
