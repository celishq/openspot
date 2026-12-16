import Foundation
import Observation

@MainActor
@Observable
public final class KeyboardFocus {
    public private(set) var picked: Shortcut.Modifiers?
    public private(set) var held: Shortcut.Modifiers = []
    public private(set) var key: String?
    public private(set) var row: String?
    @ObservationIgnored private let pause: Delay
    @ObservationIgnored private var entered: String?

    init(clock: RunClock) {
        pause = Delay(clock: clock)
    }

    public func layer(in map: KeyMap) -> Shortcut.Modifiers {
        if !held.isEmpty { return held }
        if let row, let place = map.place(of: row) { return place.layer }
        return rest(in: map)
    }

    public func lights(_ key: KeyboardKey, in map: KeyMap) -> Bool {
        guard held.isEmpty, let row, let name = key.name else { return false }
        return map.place(of: row)?.name == name
    }

    public func toggle(_ modifier: Shortcut.Modifiers, in map: KeyMap) {
        picked = rest(in: map).symmetricDifference(modifier)
    }

    public func hold(_ modifiers: Shortcut.Modifiers) {
        if held != modifiers { held = modifiers }
    }

    public func point(at key: KeyboardKey?) {
        if self.key != key?.id { self.key = key?.id }
    }

    public func enter(row item: String) {
        entered = item
        show(item)
    }

    public func leave(row item: String) {
        guard entered == item else { return }
        entered = nil
        show(nil)
    }

    func end() {
        pause.cancel()
        entered = nil
        if picked != nil { picked = nil }
        if row != nil { row = nil }
        hold([])
        point(at: nil)
    }

    private func rest(in map: KeyMap) -> Shortcut.Modifiers {
        picked ?? map.layers.first ?? .option
    }

    private func show(_ item: String?) {
        guard item != row else { return pause.cancel() }
        guard row == nil || item == nil else {
            pause.cancel()
            row = item
            return
        }
        pause.after(.seconds(MotionTokens.hoverIntent)) { [weak self] in self?.row = item }
    }
}
