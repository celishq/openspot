import AppKit
import SwiftUI

struct SpotPointerMove: ViewModifier {
    let action: (_ place: CGPoint?, _ moved: Bool) -> Void

    init(_ action: @escaping () -> Void) {
        self.action = { place, moved in if place != nil, moved { action() } }
    }

    init(at action: @escaping (CGPoint?) -> Void) {
        self.action = { place, moved in if place == nil || moved { action(place) } }
    }

    init(over action: @escaping (_ place: CGPoint?, _ moved: Bool) -> Void) {
        self.action = action
    }

    func body(content: Content) -> some View {
        content.onContinuousHover { phase in
            guard case .active(let place) = phase else { return action(nil, false) }
            let point = NSEvent.mouseLocation
            defer { SpotPointerPlace.last = point }
            action(place, SpotPointerPlace.last.map { $0 != point } ?? false)
        }
    }
}

@MainActor
private enum SpotPointerPlace {
    static var last: CGPoint?
}
