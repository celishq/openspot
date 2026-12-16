import Foundation

extension SpotsModel {
    public var panelTop: CGFloat {
        SpotTokens.panelTop + roomAboveCards
    }

    public var roomAboveCards: CGFloat {
        fieldRoom + requestRoom
    }

    public var fieldRect: CGRect {
        SpotTokens.fieldRect(room: fieldRoom)
    }

    public func panelOrigin(scrollOffset: CGFloat = 0) -> CGPoint {
        CGPoint(x: SpotTokens.halo, y: panelTop - scrollOffset)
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
