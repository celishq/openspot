import Foundation
import Observation

@MainActor
@Observable
public final class KeyboardFocus {
    public private(set) var picked: Shortcut.Modifiers?
    public private(set) var held: Shortcut.Modifiers = []
    public private(set) var key: String?
    public private(set) var row: String?
    @ObservationIgnored private let pointer: HoverPointer<String>

    init(clock: RunClock) {
        pointer = HoverPointer(clock: clock)
    }

    public func layer(in map: ShortcutMap) -> Shortcut.Modifiers {
        if !held.isEmpty { return held }
        if let row, let layer = map.trigger(of: row)?.layer { return layer }
        return rest(in: map)
    }

    public func lights(_ key: KeyboardKey, in map: ShortcutMap) -> Bool {
        guard held.isEmpty, let row, let trigger = map.trigger(of: row), let layer = trigger.layer else { return false }
        return key.trigger(in: layer) == trigger
    }

    public func toggle(_ modifier: Shortcut.Modifiers, in map: ShortcutMap) {
        picked = rest(in: map).symmetricDifference(modifier)
    }

    public func hold(_ modifiers: Shortcut.Modifiers) {
        if held != modifiers { held = modifiers }
    }

    public func point(at key: KeyboardKey?) {
        if self.key != key?.id { self.key = key?.id }
    }

    public func enter(row item: String) {
        pointer.enter(item, shown: row) { [weak self] in self?.row = $0 }
    }

    public func leave(row item: String) {
        pointer.leave(item, shown: row) { [weak self] in self?.row = $0 }
    }

    func end() {
        pointer.end()
        if picked != nil { picked = nil }
        if row != nil { row = nil }
        hold([])
        point(at: nil)
    }

    private func rest(in map: ShortcutMap) -> Shortcut.Modifiers {
        picked ?? map.layers.first ?? .option
    }
}
