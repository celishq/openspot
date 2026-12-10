import OpenspotCore
import SwiftUI

struct SpotDockFlight: ViewModifier, @preconcurrency Animatable {
    var progress: Double
    let home: CGSize
    let homeClip: CGRect
    let paneClip: CGRect?

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View {
        let arc = DockArc(from: home)
        content
            .offset(arc.offset(at: progress))
            .clipShape(SpotClipShape(rect: paneClip.map { arc.clip(from: homeClip, to: $0, at: progress) } ?? SpotTokens.wholeClip))
    }
}
