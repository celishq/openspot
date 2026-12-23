import SwiftUI

/// The name of a sheet: a field to write it, and a text to show it, since a field cuts words that don't fit through a
/// letter.
struct NameField: View {
    let state: SheetState
    let style: Style
    var focus: FocusState<SheetState.Focus?>.Binding
    /// What the field holds, which goes back to the name when the sheet refuses a letter.
    @State private var draft: String

    init(state: SheetState, style: Style, focus: FocusState<SheetState.Focus?>.Binding) {
        self.state = state
        self.style = style
        self.focus = focus
        _draft = State(initialValue: state.sheet.title)
    }

    private var ink: Color { style.titleInk ?? style.ink }
    private var isWritten: Bool { focus.wrappedValue == .title }

    var body: some View {
        TextField("Name", text: $draft, prompt: Text(" "))
            .textFieldStyle(.plain)
            .foregroundStyle(isWritten ? ink : .clear)
            .focused(focus, equals: .title)
            .onChange(of: draft) {
                state.rename(draft)
                if draft != state.sheet.title { draft = state.sheet.title }
            }
            .background(alignment: .leading) {
                Text(state.sheet.title.isEmpty ? state.sheet.date() : state.sheet.title)
                    .foregroundStyle(ink)
                    .opacity(!isWritten ? 1 : state.sheet.title.isEmpty ? 0.35 : 0)
                    .lineLimit(1)
                    .minimumScaleFactor(0.75)
                    .accessibilityHidden(true)
            }
            .font(style.titleFont)
    }
}
