import OpenspotCore
import SwiftUI

struct SpotMenuDim: ViewModifier {
    let model: SpotsModel
    let index: Int?
    var aroundChip = false
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        let shade = model.panelShade
        let dims = aroundChip ? shade.isOn && model.isChipMenu : index.map(shade.dims) ?? (shade.isOn && shade.coversField)
        content.opacity(index.map(shade.hides) == true ? MotionTokens.hiddenOpacity : dims ? SpotTheme.menuDim.amount(isDark: scheme == .dark) : 1)
    }
}
