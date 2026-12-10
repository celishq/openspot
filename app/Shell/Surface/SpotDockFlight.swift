import OpenspotCore
import SwiftUI

struct SpotDockFlight: ViewModifier, @preconcurrency Animatable {
    var progress: Double
    let home: CGSize

    var animatableData: Double {
        get { progress }
        set { progress = newValue }
    }

    func body(content: Content) -> some View {
        content.offset(DockArc(from: home).offset(at: progress))
    }
}
