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
            guard let self, let window, !Task.isCancelled else { return }
            take(window)
        }
    }

    func finish(_ window: NSWindow) {
        guard wait != nil else { return }
        take(window)
    }

    private func take(_ window: NSWindow) {
        wait?.cancel()
        wait = nil
        guard model.isHubOpen, window.isVisible, let still = window.still(of: model.hub.paneFrame) else { return }
        model.keepPaneStill(still)
    }
}
