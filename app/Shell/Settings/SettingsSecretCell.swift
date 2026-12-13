import AppKit

final class SettingsSecretCell: NSTextFieldCell {
    let editor = SettingsSecretEditor()

    override func fieldEditor(for controlView: NSView) -> NSTextView? {
        editor.isFieldEditor = true
        return editor
    }
}
