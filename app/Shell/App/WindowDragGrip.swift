import AppKit
import OpenspotCore
import SwiftUI

struct WindowDragGrip: ViewModifier {
    let isOn: Bool

    func body(content: Content) -> some View {
        content.gesture(
            DragGesture(minimumDistance: SpotTokens.windowDragStart, coordinateSpace: .global).onChanged { _ in
                (NSApp.currentEvent?.window as? SpotsPanel)?.takeDrag()
            },
            isEnabled: isOn
        )
    }
}
