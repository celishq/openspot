import OpenspotCore
import SwiftUI

struct SpotCardColours: ViewModifier {
    let id: String
    @Environment(\.spotSkinTry) private var tried

    func body(content: Content) -> some View {
        let own = (tried.map(\.own) ?? SpotSkinCoat.shared.own(of: id))??.skin.colours
        let colours = own?.isEmpty == false ? own : nil
        let inks = colours.map { $0.colour(.text, isDark: false) != nil || $0.colour(.text, isDark: true) != nil } ?? false
        content
            .foregroundStyle(inks ? AnyShapeStyle(SpotTheme.ink) : AnyShapeStyle(ForegroundStyle()))
            .environment(\.spotOwnColours, colours)
    }
}
