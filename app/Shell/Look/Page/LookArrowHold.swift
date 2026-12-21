import AppKit
import OpenspotCore

@MainActor
final class LookArrowHold {
    private var keys: [Any] = []
    private var down: [UInt16: StickerNudge.Arrow] = [:]
    private var isFast = false
    private var timer: Timer?
    private var start = Date()
    private var last = Date()
    private var move: ((CGSize) -> Void)?

    func listen(_ move: @escaping (CGSize) -> Void) {
        self.move = move
        guard keys.isEmpty else { return }
        let press = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, let arrow = StickerNudge.arrow(of: event.keyCode), !(event.window?.firstResponder is NSText) else { return event }
            isFast = event.modifierFlags.contains(.shift)
            if down[event.keyCode] == nil { begin(event.keyCode, arrow) }
            return nil
        }
        let lift = NSEvent.addLocalMonitorForEvents(matching: .keyUp) { [weak self] event in
            guard let self, down[event.keyCode] != nil else { return event }
            down[event.keyCode] = nil
            if down.isEmpty { halt() }
            return nil
        }
        keys = [press, lift].compactMap { $0 }
    }

    func stop() {
        keys.forEach(NSEvent.removeMonitor)
        keys = []
        down = [:]
        halt()
    }

    private func begin(_ key: UInt16, _ arrow: StickerNudge.Arrow) {
        let isFirst = down.isEmpty
        down[key] = arrow
        guard isFirst else { return }
        start = Date()
        last = start
        move?(StickerNudge.step(Set(down.values), length: SpotTokens.skinsNudge))
        let timer = Timer(timeInterval: SpotTokens.skinsNudgeTick, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.tick() }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func tick() {
        let now = Date()
        let length = StickerNudge.speed(after: now.timeIntervalSince(start), isFast: isFast) * now.timeIntervalSince(last)
        last = now
        guard length > 0 else { return }
        move?(StickerNudge.step(Set(down.values), length: length))
    }

    private func halt() {
        timer?.invalidate()
        timer = nil
    }
}
