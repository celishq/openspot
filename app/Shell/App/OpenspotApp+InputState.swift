import AppKit
import OpenspotCore
import UniformTypeIdentifiers

extension OpenspotApp: InputState {
    func takesDrop(at point: NSPoint) -> Bool {
        liesOnPanelDrop(point) || floats.takesDrop(at: point)
    }

    var isPointerOverDrop: Bool {
        liesOnPanelDrop(NSEvent.mouseLocation)
    }

    private func liesOnPanelDrop(_ point: NSPoint) -> Bool {
        panel?.showsDrop(at: point) == true || item?.contains(point) == true
    }

    var draggedPaths: [String] {
        SpotPanelDrop.paths
    }

    func mediaType(of path: String) -> String {
        UTType(filenameExtension: URL(fileURLWithPath: path).pathExtension)?.preferredMIMEType ?? "application/octet-stream"
    }

    var isMouseDown: Bool {
        NSEvent.pressedMouseButtons & 1 != 0
    }

    var pastedPaths: [String] {
        SpotPanelDrop.paths(on: .general)
    }

    var frontApp: MacApp? {
        mac.front.outside.flatMap(MacApp.front)
    }
}
