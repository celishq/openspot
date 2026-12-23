import AppKit

extension SheetWindow {
    /// Takes the keys that move between the to-dos, clear one or leave the sheet.
    func takes(_ event: NSEvent) -> Bool {
        guard event.modifierFlags.intersection([.command, .option, .control, .shift]).isEmpty else { return false }
        if (firstResponder as? NSTextView)?.hasMarkedText() == true { return false }
        switch event.keyCode {
        case 36, 76:
            state.enter()
            return true
        case 51: return state.backspace()
        case 53:
            leave()
            return true
        case 125: return caretIsAtEdge(-1) && state.step(1)
        case 126: return caretIsAtEdge(1) && state.step(-1)
        default: return false
        }
    }

    /// Gives the keys back to the front app, and lies down on the desktop.
    private func leave() {
        state.caret.focus = nil
        makeFirstResponder(nil)
        orderOut(nil)
        orderFrontRegardless()
    }

    /// Whether the caret is on the first line of its text, for 1, or on the last, for -1.
    private func caretIsAtEdge(_ way: Int) -> Bool {
        guard let text = firstResponder as? NSTextView else { return false }
        let caret = text.firstRect(forCharacterRange: text.selectedRange(), actualRange: nil)
        let edge = text.firstRect(forCharacterRange: NSRange(location: way > 0 ? 0 : (text.string as NSString).length, length: 0), actualRange: nil)
        return abs(caret.midY - edge.midY) < 4
    }

    /// The keys of the sheet and of the Edit menu, since a program with no menu bar has none.
    func edits(_ event: NSEvent) -> Bool {
        let keys = event.modifierFlags.intersection([.command, .option, .control, .shift])
        let acts: [Character: Selector] = [
            "x": #selector(NSText.cut(_:)), "c": #selector(NSText.copy(_:)), "v": #selector(NSText.paste(_:)),
            "a": #selector(NSText.selectAll(_:)), "z": Selector(("undo:"))
        ]
        guard let key = Self.letter(of: event) else { return false }
        if keys == [.command, .shift], key == "z" { return NSApp.sendAction(Selector(("redo:")), to: nil, from: self) }
        guard keys == .command else { return false }
        if let command = SheetCommand.all(in: state.look).first(where: { $0.key(in: state.look) == key }) {
            command.run(on: state)
            return true
        }
        if let act = acts[key] { return NSApp.sendAction(act, to: nil, from: self) }
        return false
    }

    /// The Latin letter or the number of a key, whatever alphabet the person types in.
    private static func letter(of event: NSEvent) -> Character? {
        [6: "z", 7: "x", 8: "c", 9: "v", 0: "a", 45: "n", 37: "l", 18: "1", 19: "2", 20: "3", 21: "4", 23: "5", 22: "6"][event.keyCode]
    }
}
