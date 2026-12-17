import Observation
import SwiftUI

@MainActor
@Observable
final class LookScheme {
    static let shared = LookScheme()

    var isDark: Bool?

    func colorScheme(over base: ColorScheme) -> ColorScheme {
        if let worn = SpotSkinCoat.shared.worn, worn.hasPhoto { return worn.isLight ? .light : .dark }
        return isDark.map { $0 ? .dark : .light } ?? base
    }
}
