import AppKit
import UniformTypeIdentifiers

@MainActor
enum SpotTextEditor {
    static func open(_ file: URL) async {
        guard let editor = NSWorkspace.shared.urlForApplication(toOpen: .plainText) else {
            _ = await NSWorkspace.shared.opens(file)
            return
        }
        _ = try? await NSWorkspace.shared.open([file], withApplicationAt: editor, configuration: NSWorkspace.OpenConfiguration())
    }
}
