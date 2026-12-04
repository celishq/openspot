import AppKit
import OpenspotCore
import SwiftUI

struct PanelDragGrip: ViewModifier {
    let isOn: Bool

    func body(content: Content) -> some View {
        content.gesture(
            DragGesture(minimumDistance: SpotTokens.panelDragStart, coordinateSpace: .global).onChanged { _ in
                (NSApp.currentEvent?.window as? SpotsPanel)?.takeDrag()
            },
            isEnabled: isOn
        )
    }
}
