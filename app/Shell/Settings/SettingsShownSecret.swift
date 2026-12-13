import AppKit
import OpenspotCore
import SwiftUI

struct SettingsShownSecret: NSViewRepresentable {
    let value: String
    let row: SettingRow
    let book: SettingsBook

    func makeNSView(context: Context) -> NSTextField {
        let cell = SettingsSecretCell(textCell: value)
        let field = NSTextField()
        field.cell = cell
        field.isEditable = false
        field.isSelectable = true
        field.isBordered = false
        field.isBezeled = false
        field.drawsBackground = false
        field.textColor = .labelColor
        field.font = SpotType.pageSecretMeasure
        field.lineBreakMode = .byClipping
        field.usesSingleLineMode = true
        cell.wraps = false
        cell.isScrollable = true
        field.setContentCompressionResistancePriority(.defaultLow, for: .horizontal)
        return field
    }

    func updateNSView(_ field: NSTextField, context: Context) {
        if field.stringValue != value { field.stringValue = value }
        (field.cell as? SettingsSecretCell)?.editor.copies = { [book, row] in book.copy(secret: $0, of: row) }
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView field: NSTextField, context: Context) -> CGSize? {
        CGSize(width: proposal.width ?? field.intrinsicContentSize.width, height: field.intrinsicContentSize.height)
    }
}
