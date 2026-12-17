import SwiftUI

struct SpotSkinScheme: ViewModifier {
    let own: SpotWornSkin??
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        content.environment(\.colorScheme, own.map { $0.flatMap { $0.hasPhoto ? ($0.isLight ? .light : .dark) : nil } ?? scheme } ?? scheme)
    }
}
