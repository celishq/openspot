import AppKit
import OpenspotCore
import SwiftUI

@MainActor
enum PlaygroundWindow {
    private static var kept: (playground: Playground, window: SpotSheetWindow)?

    static func show(model: SpotsModel, at place: String?) async -> Bool {
        let (playground, window) = if let kept { kept } else { await make(model: model) }
        kept = (playground, window)
        guard playground.open(at: place) else { return false }
        if model.isShown { model.host.dismiss() }
        window.show()
        return true
    }

    private static func make(model: SpotsModel) async -> (Playground, SpotSheetWindow) {
        let guide = await Task.detached {
            Bundle.main.url(forResource: "DOCS", withExtension: "md").flatMap { try? String(contentsOf: $0, encoding: .utf8) } ?? ""
        }.value
        let playground = Playground(guide: guide, frames: PlaygroundFrames(folder: model.files.playground))
        playground.read()
        let window = SpotSheetWindow.make(pages: "Playground", name: "playground-window", content: PlaygroundView(playground: playground))
        window.closed = {
            playground.save()
            kept = nil
        }
        return (playground, window)
    }
}
