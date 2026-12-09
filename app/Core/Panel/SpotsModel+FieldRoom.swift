import Foundation

extension SpotsModel {
    public var panelTop: CGFloat {
        SpotTokens.panelTop + fieldRoom
    }

    public var fieldRect: CGRect {
        SpotTokens.fieldRect(room: fieldRoom)
    }

    public func panelOrigin(scrollOffset: CGFloat = 0) -> CGPoint {
        SpotTokens.panelOrigin(scrollOffset: scrollOffset, fieldRoom: fieldRoom)
    }

    public func takeFieldRoom(_ room: CGFloat) {
        guard room != fieldRoom else { return }
        asOnePress {
            change(.move) {
                fieldRoom = room
                takePlacements()
            }
        }
    }
}
