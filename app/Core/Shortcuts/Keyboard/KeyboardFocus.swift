import Foundation
import Observation

@MainActor
@Observable
public final class KeyboardFocus {
    public private(set) var picked: PressedModifiers?
    public private(set) var held = PressedModifiers()
    public private(set) var key: String?
    public private(set) var clicked: String?
    public private(set) var row: String?
    @ObservationIgnored private let pointer: HoverPointer<String>

    init(clock: RunClock) {
        pointer = HoverPointer(clock: clock)
    }

    public func pressed(in map: ShortcutMap) -> PressedModifiers {
        if !held.layer.isEmpty { return held }
        if let row, let layer = map.trigger(of: row)?.layer { return PressedModifiers(left: layer) }
        return rest(in: map)
    }

    public func lights(_ key: KeyboardKey, in map: ShortcutMap) -> Bool {
        guard held.layer.isEmpty, let row, let trigger = map.trigger(of: row), let layer = trigger.layer else { return false }
        return key.trigger(in: layer) == trigger
    }

    public func toggle(_ key: KeyboardKey, in map: ShortcutMap) {
        var next = rest(in: map)
        next.toggle(key)
        picked = next
    }

    public func click(_ key: KeyboardKey?) {
        if clicked != key?.id { clicked = key?.id }
    }

    public func hold(_ modifiers: PressedModifiers) {
        if held != modifiers { held = modifiers }
    }

    public func point(at key: KeyboardKey?) {
        guard self.key != key?.id else { return }
        self.key = key?.id
        click(nil)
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
        hold(PressedModifiers())
        point(at: nil)
        click(nil)
    }

    private func rest(in map: ShortcutMap) -> PressedModifiers {
        picked ?? PressedModifiers(left: map.layers.first ?? .option)
    }
}
