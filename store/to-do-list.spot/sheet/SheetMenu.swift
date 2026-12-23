import SwiftUI

/// The acts on a whole sheet, each with its key.
struct SheetMenu: View {
    let state: SheetState

    var body: some View {
        item(.add, icon: "plus")
        Divider()
        item(.nextLook, icon: "paintpalette")
        Picker("Look", selection: Binding(get: { state.sheet.look }, set: { state.wear($0) })) {
            Text("As in Settings").tag(Look?.none)
            Divider()
            ForEach(Look.allCases, id: \.self) { Text($0.rawValue).tag(Optional($0)) }
        }
        .pickerStyle(.menu)
        if !state.look.colors.isEmpty { colors }
        Divider()
        Button("Delete Sheet", systemImage: "trash", role: .destructive) { state.tell(.delete) }
    }

    private func item(_ command: SheetCommand, icon: String) -> some View {
        Button(command.title, systemImage: icon) { command.run(on: state) }.keyboardShortcut(shortcut(of: command))
    }

    private var colors: some View {
        Menu("Color") {
            ForEach(state.look.colors, id: \.self) { color in
                let command = SheetCommand.paint(color)
                Toggle(command.title, isOn: Binding(get: { state.color == color }, set: { _ in command.run(on: state) })).keyboardShortcut(shortcut(of: command))
            }
        }
    }

    private func shortcut(of command: SheetCommand) -> KeyboardShortcut { KeyboardShortcut(KeyEquivalent(command.key(in: state.look))) }
}
