import AppKit
import SwiftUI

struct SpotPointerMove: ViewModifier {
    let action: (CGPoint?) -> Void
    var hover: (CGPoint?) -> Void = { _ in }

    init(_ action: @escaping () -> Void) {
        self.action = { if $0 != nil { action() } }
    }

    init(at action: @escaping (CGPoint?) -> Void, hover: @escaping (CGPoint?) -> Void = { _ in }) {
        self.action = action
        self.hover = hover
    }

    func body(content: Content) -> some View {
        content.onContinuousHover { phase in
            guard case .active(let place) = phase else {
                hover(nil)
                return action(nil)
            }
            hover(place)
            let point = NSEvent.mouseLocation
            defer { SpotPointerPlace.last = point }
            if let last = SpotPointerPlace.last, last != point { action(place) }
        }
    }
}

@MainActor
private enum SpotPointerPlace {
    static var last: CGPoint?
}
