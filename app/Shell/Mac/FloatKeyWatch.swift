import AppKit
import OpenspotCore

@MainActor
final class FloatKeyWatch {
    private var timer: Timer?

    func watch(_ shortcut: Shortcut, release: @escaping @MainActor () -> Void) {
        stop()
        guard !shortcut.modifiers.isEmpty else { return release() }
        let timer = Timer(timeInterval: 1.0 / 60, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated {
                guard !Shortcut.Modifiers(NSEvent.modifierFlags).isSuperset(of: shortcut.modifiers) else { return }
                self?.stop()
                release()
            }
        }
        timer.tolerance = 1.0 / 240
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }
}
