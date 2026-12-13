import AppKit

final class SettingsSecretEditor: NSTextView {
    var copies: (String) -> Void = { _ in }

    override func copy(_ sender: Any?) {
        let text = (string as NSString).substring(with: selectedRange())
        guard !text.isEmpty else { return }
        copies(text)
    }

    override func writeSelection(to board: NSPasteboard, types: [NSPasteboard.PasteboardType]) -> Bool {
        false
    }
}
