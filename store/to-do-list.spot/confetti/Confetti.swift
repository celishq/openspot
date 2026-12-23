import AppKit
import QuartzCore

/// A burst of scraps from both sides of a sheet whose list is done. It lies over the screen, takes no click, and goes
/// when the last piece has faded.
@MainActor
final class Confetti: NSObject {
    private static var bursts: Set<Confetti> = []
    private static let count = 130

    private let window: NSPanel
    private let flakes: [Flake]
    private var link: CADisplayLink?
    private var start: CFTimeInterval?
    private var last: CFTimeInterval = 0

    static func burst(of scraps: Scraps, from paper: CGRect, on screen: NSScreen) {
        guard !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion else { return }
        let burst = Confetti(of: scraps, from: paper, on: screen)
        bursts.insert(burst)
        burst.play()
    }

    private init(of scraps: Scraps, from paper: CGRect, on screen: NSScreen) {
        window = NSPanel(contentRect: screen.frame, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        let scale = screen.backingScaleFactor * 1.5
        let area = paper.offsetBy(dx: -screen.frame.minX, dy: -screen.frame.minY)
        let turns = scraps.turns(scale: scale)
        flakes = (0..<Self.count).map { index in
            let isLeft = index.isMultiple(of: 2)
            let side = CGPoint(x: isLeft ? area.minX : area.maxX, y: area.minY + area.height * 0.35)
            return Flake(turns: turns.randomElement() ?? [], scale: scale, at: side, aim: .pi * (isLeft ? 0.66 : 0.34) + .random(in: -0.62...0.62))
        }
        super.init()
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = false
        window.ignoresMouseEvents = true
        window.isReleasedWhenClosed = false
        window.level = NSWindow.Level(rawValue: NSWindow.Level.floating.rawValue + 1)
        window.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        let view = NSView(frame: CGRect(origin: .zero, size: screen.frame.size))
        view.wantsLayer = true
        window.contentView = view
        flakes.forEach { view.layer?.addSublayer($0.layer) }
    }

    private func play() {
        window.orderFrontRegardless()
        link = window.contentView?.displayLink(target: self, selector: #selector(tick))
        link?.add(to: .main, forMode: .common)
    }

    @objc private func tick(_ link: CADisplayLink) {
        let now = link.timestamp, start = start ?? now
        self.start = start
        guard now - start < Flake.life else { return end() }
        let step = last == 0 ? 0 : min(1.0 / 30, now - last)
        last = now
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        flakes.forEach { $0.move(by: step, at: now - start) }
        CATransaction.commit()
    }

    private func end() {
        link?.invalidate()
        window.close()
        Self.bursts.remove(self)
    }
}
