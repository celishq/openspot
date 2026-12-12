import AppKit
import OpenspotCore
import SwiftUI

struct LibrarySearchField: NSViewRepresentable {
    let model: SpotsModel
    let text: String
    let focus: Int

    func makeNSView(context: Context) -> NSSearchField {
        let field = NSSearchField()
        field.cell = LibrarySearchCell(textCell: "")
        field.placeholderString = "Search"
        field.controlSize = .large
        field.isBezeled = false
        field.isBordered = false
        field.drawsBackground = false
        field.focusRingType = .none
        field.sendsSearchStringImmediately = true
        field.delegate = context.coordinator
        field.stringValue = text
        field.setContentHuggingPriority(.defaultLow, for: .horizontal)
        context.coordinator.focus = focus
        return field
    }

    func updateNSView(_ field: NSSearchField, context: Context) {
        context.coordinator.model = model
        if field.stringValue != text { field.stringValue = text }
        guard focus != context.coordinator.focus else { return }
        context.coordinator.focus = focus
        DispatchQueue.main.async { field.window?.makeFirstResponder(field) }
    }

    func makeCoordinator() -> Typing {
        Typing(model: model)
    }

    @MainActor
    final class Typing: NSObject, NSSearchFieldDelegate {
        var model: SpotsModel
        var focus = 0

        init(model: SpotsModel) {
            self.model = model
        }

        func controlTextDidChange(_ note: Notification) {
            guard let field = note.object as? NSSearchField else { return }
            model.searchLibrary(field.stringValue)
        }
    }
}
