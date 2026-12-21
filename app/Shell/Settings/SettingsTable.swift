import OpenspotCore
import SwiftUI

struct SettingsTable<Rows: View, Empty: View, Field: View>: View {
    @Binding var selected: String?
    let add: String?
    var canAdd = true
    let remove: String?
    var canRemove = true
    let onAdd: () -> Void
    let onRemove: (String) -> Void
    @ViewBuilder let rows: () -> Rows
    @ViewBuilder let empty: () -> Empty
    @ViewBuilder let field: () -> Field

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            List(selection: $selected, content: rows)
                .listStyle(.bordered(alternatesRowBackgrounds: true))
                .frame(height: SpotTokens.pageTableHeight)
                .overlay(content: empty)
            HStack(spacing: 0) {
                if let add {
                    Button(action: onAdd) { symbol("plus") }
                        .disabled(!canAdd)
                        .help(add)
                        .accessibilityLabel(add)
                    Divider().frame(height: SpotTokens.pageTableButton)
                }
                if let remove {
                    Button {
                        guard let selected else { return }
                        self.selected = nil
                        onRemove(selected)
                    } label: {
                        symbol("minus")
                    }
                    .disabled(selected == nil || !canRemove)
                    .keyboardShortcut(.delete, modifiers: .command)
                    .help("\(remove) (⌘⌫)")
                    .accessibilityLabel(remove)
                }
                field()
            }
            .buttonStyle(.borderless)
        }
    }

    private func symbol(_ name: String) -> some View {
        Image(systemName: name).frame(width: SpotTokens.pageTableButton, height: SpotTokens.pageTableButton)
    }
}
