import AppKit
import OpenspotCore

@MainActor
final class PaneCamera {
    private static let pause = Duration.milliseconds(400)

    private let model: SpotsModel
    private var wait: Task<Void, Never>?

    init(model: SpotsModel) {
        self.model = model
    }

    func shoot(_ window: NSWindow) {
        wait?.cancel()
        wait = Task { [weak self, weak window] in
            try? await Task.sleep(for: Self.pause, tolerance: Self.pause)
            guard let self, let window, !Task.isCancelled, model.isHubOpen, window.isVisible else { return }
            guard let still = window.still(of: model.hub.paneFrame) else { return }
            model.keepPaneStill(still)
        }
    }
}
