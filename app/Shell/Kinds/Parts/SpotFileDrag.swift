import AppKit
import OpenspotCore

@MainActor
final class SpotFileDrag: NSObject, NSDraggingSource {
    private static var current: SpotFileDrag?

    private let onDrop: () -> Void
    private let onEnd: () -> Void

    private init(onDrop: @escaping () -> Void, onEnd: @escaping () -> Void) {
        self.onDrop = onDrop
        self.onEnd = onEnd
    }

    @discardableResult
    static func begin(_ paths: [String], onDrop: @escaping () -> Void, onEnd: @escaping () -> Void) -> Bool {
        let existing = paths.filter { FileManager.default.fileExists(atPath: $0) }
        guard !existing.isEmpty, let event = NSApp.currentEvent, let view = event.window?.contentView else { return false }
        let point = view.convert(event.locationInWindow, from: nil)
        let items = existing.enumerated().map { index, path in
            let item = NSDraggingItem(pasteboardWriter: URL(fileURLWithPath: path) as NSURL)
            let icon = NSWorkspace.shared.icon(forFile: path)
            let shift = CGFloat(min(index, 3)) * SpotTokens.dragFan
            item.setDraggingFrame(NSRect(x: point.x - SpotTokens.dragIconSide / 2 + shift, y: point.y - SpotTokens.dragIconSide / 2 - shift, width: SpotTokens.dragIconSide, height: SpotTokens.dragIconSide), contents: icon)
            return item
        }
        let drag = SpotFileDrag(onDrop: onDrop, onEnd: onEnd)
        current = drag
        view.beginDraggingSession(with: items, event: event, source: drag)
        return true
    }

    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
        context == .outsideApplication ? [.copy, .move, .generic] : []
    }

    func draggingSession(_ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation) {
        let isOwn = (NSApp.delegate as? any InputState)?.takesDrop(at: screenPoint) == true
        if !operation.isEmpty, !isOwn { onDrop() }
        onEnd()
        Self.current = nil
    }
}
