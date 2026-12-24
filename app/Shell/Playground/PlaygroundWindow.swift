import AppKit
import OpenspotCore
import SwiftUI

@MainActor
enum PlaygroundWindow {
    private static var kept: (playground: Playground, window: AppWindow)?

    static func show(model: SpotsModel, at place: PlaygroundPlace?) async -> Bool {
        let (playground, window) = if let kept { kept } else { make(model: model) }
        kept = (playground, window)
        guard playground.open(at: place) else { return false }
        if model.isShown { model.host.dismiss() }
        window.show()
        return true
    }

    private static func make(model: SpotsModel) -> (Playground, AppWindow) {
        let playground = Playground(guide: SpotMac().mac.guide, examples: SpotMac().mac.frames, frames: PlaygroundFrames(folder: model.files.playground))
        playground.read()
        let window = AppWindow(pages: "Playground", name: "playground-window", size: SpotTokens.playgroundWindowSize, content: PlaygroundView(playground: playground))
        window.closed = {
            playground.save()
            kept = nil
        }
        return (playground, window)
    }
}
