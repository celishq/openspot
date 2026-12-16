import Foundation
import Observation

@MainActor
@Observable
public final class KeyRecording {
    public private(set) var held: Shortcut.Modifiers = []
    public private(set) var pressed: String?
    public private(set) var isKeyDown = false
    public internal(set) var status: KeyStatus?
    @ObservationIgnored private var lastHeld: Shortcut.Modifiers = []
    @ObservationIgnored private(set) var pressedCode: UInt32?
    @ObservationIgnored private(set) var taken = TakenKeys()
    @ObservationIgnored private var item: String?

    public init(status: KeyStatus? = nil) {
        self.status = status
    }

    func start() {
        if status != nil { status = nil }
        clear()
    }

    func clear() {
        if !held.isEmpty { held = [] }
        lastHeld = []
        if pressed != nil { pressed = nil }
        pressedCode = nil
        if isKeyDown { isKeyDown = false }
    }

    func take(_ taken: TakenKeys, recording item: String? = nil) {
        self.taken = taken
        self.item = item
    }

    func hold(_ modifiers: Shortcut.Modifiers) -> UInt32? {
        guard modifiers != held else { return nil }
        held = modifiers
        if !modifiers.isEmpty { lastHeld = modifiers }
        if isKeyDown, let pressedCode { return pressedCode }
        if !modifiers.isEmpty, status != nil { status = nil }
        return nil
    }

    func release() {
        if isKeyDown { isKeyDown = false }
    }

    func press(_ code: UInt32) {
        pressedCode = code
    }

    func refuse(code: UInt32, modifiers: Shortcut.Modifiers) {
        pressed = Shortcut.keyLabel(of: code)
        isKeyDown = pressed != nil
        if let key = pressed, modifiers.contains(.shift), !modifiers.makesShortcut {
            let typed = key.count == 1 && key.first?.isLetter == true ? "types a capital \(key)" : "types"
            status = KeyStatus(words: "`⇧\(key)` \(typed) in every app. Hold `⌃`, `⌥` or `⌘` with it.")
            return
        }
        status = KeyStatus(words: pressed == nil && modifiers.makesShortcut
            ? "Openspot cannot use that key. Try a letter, a digit, a sign or an arrow."
            : "Hold ⌃, ⌥ or ⌘ with a key.")
    }

    func refuseAppKey(_ shortcut: Shortcut) {
        pressed = shortcut.keyLabel
        isKeyDown = true
        status = KeyStatus(words: "\(Self.appWords(shortcut)).")
    }

    func check(_ shortcut: Shortcut) {
        status = KeyStatus(words: words(for: shortcut), isTaken: isTaken(shortcut))
    }

    func appCameToFront(_ name: String) {
        guard !held.isEmpty else { return }
        status = KeyStatus(words: "\(held.marks) and a key opened \(name). Change it there, or press another key.")
        held = []
    }

    func inputSourceChanged() {
        let modifiers = held.isEmpty ? lastHeld : held
        guard !modifiers.isEmpty else { return }
        let key = taken.all.first { $0.trigger.layer == modifiers && SystemKeys.switchesInput($0) }
        status = KeyStatus(words: "`\(key?.trigger.label ?? modifiers.marks)` switches the input source. Free it in Keyboard Shortcuts.")
        held = []
    }

    func isTaken(_ shortcut: Shortcut) -> Bool {
        use(of: shortcut)?.isTaken == true
    }

    private func use(of shortcut: Shortcut) -> KeyStatus? {
        taken.status(of: .key(shortcut), by: item)
    }

    func words(for shortcut: Shortcut) -> String {
        guard let use = use(of: shortcut) else { return "\(shortcut.label) is free." }
        return "\(shortcut.label) \(use.words)."
    }

    static func appWords(_ shortcut: Shortcut) -> String {
        "`\(shortcut.label)` \(Shortcut.appUse). Hold `⌥` or `⌃` with a key"
    }
}
