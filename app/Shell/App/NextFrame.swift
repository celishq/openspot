import AppKit

@MainActor
final class NextFrame: NSObject {
    private var waiting: [@MainActor () -> Void] = []
    private var link: CADisplayLink?
    private weak var screen: NSScreen?

    func run(in view: NSView?, _ body: @escaping @MainActor () -> Void) {
        guard let view, view.window?.isVisible == true, let screen = view.window?.screen ?? NSScreen.main else { return DispatchQueue.main.async(execute: body) }
        waiting.append(body)
        if link == nil || self.screen != screen {
            link?.invalidate()
            let link = screen.displayLink(target: self, selector: #selector(tick))
            link.add(to: .main, forMode: .common)
            self.link = link
            self.screen = screen
        }
        link?.isPaused = false
    }

    @objc private func tick() {
        link?.isPaused = true
        let bodies = waiting
        waiting = []
        bodies.forEach { $0() }
    }
}
