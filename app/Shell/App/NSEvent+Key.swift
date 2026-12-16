import AppKit
import Carbon.HIToolbox
import OpenspotCore

extension NSEvent {
    @MainActor var actionKey: ActionKey? {
        let isCommand = modifierFlags.contains(.command)
        let isShift = modifierFlags.contains(.shift)
        let name: String
        switch Int(keyCode) {
        case kVK_Return, kVK_ANSI_KeypadEnter: name = "return"
        case kVK_Delete: name = "backspace"
        case kVK_Escape: name = "escape"
        case kVK_UpArrow: name = "up"
        case kVK_DownArrow: name = "down"
        case kVK_LeftArrow: name = "left"
        case kVK_RightArrow: name = "right"
        case kVK_Tab: name = "tab"
        case kVK_PageUp: name = "pageup"
        case kVK_PageDown: name = "pagedown"
        default:
            guard let typed = charactersIgnoringModifiers else { return nil }
            return ActionKey(typed: typed, code: keyCode, isCommand: isCommand, isShift: isShift, latin: SpotKeyLayouts.latin)
        }
        return ActionKey(name: name, isCommand: isCommand, isShift: isShift, isRepeat: isARepeat)
    }

    var keyModifiers: Shortcut.Modifiers {
        Shortcut.Modifiers(modifierFlags)
    }

    var pressedModifiers: PressedModifiers {
        let sides: [(modifier: Shortcut.Modifiers, left: Int32, right: Int32)] = [
            (.command, NX_DEVICELCMDKEYMASK, NX_DEVICERCMDKEYMASK), (.control, NX_DEVICELCTLKEYMASK, NX_DEVICERCTLKEYMASK),
            (.option, NX_DEVICELALTKEYMASK, NX_DEVICERALTKEYMASK), (.shift, NX_DEVICELSHIFTKEYMASK, NX_DEVICERSHIFTKEYMASK)
        ]
        var (left, right) = (Shortcut.Modifiers(), Shortcut.Modifiers())
        for side in sides where keyModifiers.contains(side.modifier) {
            let isRight = modifierFlags.rawValue & UInt(side.right) != 0
            if isRight { right.insert(side.modifier) }
            if !isRight || modifierFlags.rawValue & UInt(side.left) != 0 { left.insert(side.modifier) }
        }
        return PressedModifiers(left: left, right: right)
    }
}

extension Shortcut.Modifiers {
    init(_ flags: NSEvent.ModifierFlags) {
        self = []
        if flags.contains(.command) { insert(.command) }
        if flags.contains(.control) { insert(.control) }
        if flags.contains(.option) { insert(.option) }
        if flags.contains(.shift) { insert(.shift) }
    }
}
