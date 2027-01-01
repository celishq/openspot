import AppKit
import OpenspotCore

@MainActor
struct FloatEvents {
    let model: SpotsModel
    let id: String
    private var isSideways: Bool?

    init(model: SpotsModel, id: String) {
        self.model = model
        self.id = id
    }

    mutating func take(_ event: NSEvent, in window: NSWindow) -> Bool {
        switch event.type {
        case .keyDown: event.actionKey.map { !window.textKeeps($0) && model.handleFloatKey($0, in: id) } ?? false
        case .rightMouseDown: model.opensMenu(inFloat: id)
        case .scrollWheel: takeScroll(event)
        default: false
        }
    }

    private mutating func takeScroll(_ event: NSEvent) -> Bool {
        let (dx, dy) = (event.scrollingDeltaX, event.scrollingDeltaY)
        if event.phase.contains(.began) || (event.phase.isEmpty && event.momentumPhase.isEmpty) { isSideways = nil }
        if isSideways == nil, dx != 0 || dy != 0 { isSideways = abs(dx) > abs(dy) }
        return isSideways == true && model.scrollTable(ofFloat: id, by: -dx)
    }
}
