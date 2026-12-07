import AppKit
import OpenspotCore

extension OpenspotApp: InputState {
    func takesDrop(at point: NSPoint) -> Bool {
        liesOnPanelDrop(point) || windows.floatTakesDrop(at: point)
    }

    var isPointerOverDrop: Bool {
        liesOnPanelDrop(NSEvent.mouseLocation)
    }

    var isPointerOverWindow: Bool {
        windows.isPointerOverWindow
    }

    private func liesOnPanelDrop(_ point: NSPoint) -> Bool {
        panel?.showsDrop(at: point) == true || item?.contains(point) == true
    }

    var draggedPaths: [String] {
        SpotPanelDrop.paths
    }

    var isMouseDown: Bool {
        NSEvent.pressedMouseButtons & 1 != 0
    }

    var pastedPaths: [String] {
        SpotPanelDrop.paths(on: .general)
    }

    var frontApp: FrontApp? {
        mac.front.outside.flatMap(FrontApp.init)
    }
}
