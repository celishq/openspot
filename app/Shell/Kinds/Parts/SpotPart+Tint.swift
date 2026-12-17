import OpenspotCore
import SwiftUI

extension SpotPart {
    @MainActor func tint(onSolid: Bool) -> SpotColor {
        SpotToneWords.colour(of: tone) ?? SpotTheme.ink(onSolid: onSolid)
    }
}
