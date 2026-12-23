import SwiftUI

/// The acts on a whole sheet, each with its key.
struct SheetMenu: View {
    let state: SheetState

    var body: some View {
        Button("New Sheet", systemImage: "plus") { state.tell(.add) }.keyboardShortcut("n")
        Divider()
        Button("Next Look", systemImage: "paintpalette") { state.wear(state.look.next) }.keyboardShortcut("l")
        Picker("Look", selection: Binding(get: { state.sheet.look }, set: { state.wear($0) })) {
            Text("As in Settings").tag(Look?.none)
            Divider()
            ForEach(Look.allCases, id: \.self) { Text($0.rawValue).tag(Optional($0)) }
        }
        .pickerStyle(.menu)
        if state.look == .sticker { colors }
        Divider()
        Button("Throw Away", systemImage: "trash", role: .destructive) { state.tell(.throwAway) }
    }

    private var colors: some View {
        Menu("Color") {
            ForEach(Array(StickerColor.allCases.enumerated()), id: \.element) { index, color in
                Toggle(color.name, isOn: Binding(get: { state.color == color }, set: { _ in state.paint(color) }))
                    .keyboardShortcut(KeyEquivalent(Character("\(index + 1)")))
            }
        }
    }
}
