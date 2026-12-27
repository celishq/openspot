import OpenspotCore
import SwiftUI

struct SpotGlassLook {
    static let regular = SpotGlassLook(variant: .regular)

    let variant: Theme.Glass
    var tint: Color?
    var isInteractive = false

    func tint(_ color: Color) -> SpotGlassLook {
        var look = self
        look.tint = color
        return look
    }

    func interactive(_ isInteractive: Bool) -> SpotGlassLook {
        var look = self
        look.isInteractive = isInteractive
        return look
    }

    @available(macOS 26.0, *)
    var glass: Glass {
        let base: Glass = switch variant {
        case .clear: .clear
        case .regular: .regular
        }
        return base.tint(tint).interactive(isInteractive)
    }

    func frost(in scheme: ColorScheme) -> Material {
        switch variant {
        case .clear: .ultraThinMaterial
        case .regular: scheme == .light ? .thickMaterial : .regularMaterial
        }
    }
}
