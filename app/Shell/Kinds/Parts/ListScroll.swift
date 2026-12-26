import SwiftUI

@MainActor
final class ListScroll {
    struct Span: Equatable {
        var top: CGFloat = 0
        var end: CGFloat = 0
        var offset: CGFloat = 0
        var height: CGFloat = 0

        init() {}

        init(_ geometry: ScrollGeometry) {
            top = -geometry.contentInsets.top
            end = max(geometry.contentSize.height + geometry.contentInsets.bottom - geometry.containerSize.height, top)
            offset = geometry.contentOffset.y
            height = geometry.containerSize.height
        }
    }

    struct Edges: Equatable {
        let toTop: Bool
        let toEnd: Bool
    }

    var span = Span()
    var aim: CGFloat = 0
    var isNudging = false
    var edges: Edges?
    var follow: () -> Void = {}

    var target: CGFloat {
        aim - span.top
    }

    func aim(by step: CGFloat) -> CGFloat {
        min(max(aim + step, span.top), span.end)
    }

    func move(by step: CGFloat) -> CGFloat {
        let next = aim(by: step)
        let moved = next - aim
        guard moved != 0 else { return 0 }
        aim = next
        follow()
        return moved
    }
}
