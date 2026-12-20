import AppKit
import OpenspotCore
import SwiftUI

@MainActor
final class PaneStudio {
    private static let pause = Duration.milliseconds(400)

    private let model: SpotsModel
    private lazy var studio = CardStudio(rest: ScrollRest())
    private var wait: Task<Void, Never>?

    init(model: SpotsModel) {
        self.model = model
    }

    func draw(beside window: NSWindow) {
        wait?.cancel()
        wait = Task { [weak self, weak window] in
            try? await Task.sleep(for: Self.pause, tolerance: Self.pause)
            guard let self, let window, !Task.isCancelled, model.isHubOpen, model.hub.isFilled else { return }
            shoot(beside: window)
        }
    }

    private func shoot(beside window: NSWindow) {
        let size = CGSize(width: SpotTokens.windowWidth, height: SpotTokens.windowHeight)
        let view = SpotsView(model: model, drawsMenu: false).environment(\.spotIsShown, true)
        _ = studio.shoot("pane", view, size: size, beside: window, waits: true) { [model] image, _ in
            model.keepPaneStill(image)
        }
    }
}
