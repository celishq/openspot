import OpenspotCore
import SwiftUI

struct SpotGlassEffect<Edge: Shape>: ViewModifier {
    let isOn: Bool
    let shape: Edge
    var look: SpotGlassLook?
    @Environment(\.spotMaterial) private var material
    @Environment(\.colorScheme) private var scheme

    func body(content: Content) -> some View {
        switch material {
        case .glass:
            content.spotSystemGlass(isOn ? shown : nil, in: shape)
        case .frost:
            content.modifier(SpotFrost(look: isOn ? shown : nil, shape: shape))
        case .flat:
            content.overlay { shape.stroke(isOn ? SpotTheme.pictureRim : .clear, lineWidth: SpotTokens.pictureRimLine) }
        }
    }

    private var shown: SpotGlassLook {
        look ?? SpotGlassLook(variant: SpotTheme.glassVariant, tint: SpotTheme.glassTint.color(in: scheme))
    }
}

extension View {
    func spotGlass(_ isOn: Bool = true, in shape: some Shape) -> some View {
        modifier(SpotGlassEffect(isOn: isOn, shape: shape))
    }

    func spotGlass(_ look: SpotGlassLook, in shape: some Shape) -> some View {
        modifier(SpotGlassEffect(isOn: true, shape: shape, look: look))
    }

    fileprivate func spotSystemGlass(_ look: SpotGlassLook?, in shape: some Shape) -> some View {
        if #available(macOS 26.0, *) {
            return glassEffect(look?.glass ?? .identity, in: shape)
        }
        return modifier(SpotFrost(look: look, shape: shape))
    }
}
