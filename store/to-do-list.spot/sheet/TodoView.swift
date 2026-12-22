import SwiftUI

/// One line: its box, its words and, under the pointer, the cross that takes it away.
struct TodoView: View {
    let todo: Todo
    let isLast: Bool
    let style: Style
    let state: SheetState
    var focus: FocusState<SheetState.Focus?>.Binding
    @State private var hovers = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 9) {
            Button { todo.isBlank ? state.writeAtEnd() : state.tick(todo.id) } label: {
                TickBox(done: todo.done, box: style.box, ink: style.tick, seed: todo.id)
                    .opacity(todo.isBlank ? 0.35 : 1)
                    .frame(width: 15, height: 15)
                    .contentShape(Rectangle().inset(by: -8))
            }
            .buttonStyle(.plain)
            .alignmentGuide(.firstTextBaseline) { $0[.bottom] - 2.5 }
            .accessibilityLabel(todo.done ? "Done" : "To do")
            words.padding(.trailing, 14)
        }
        .padding(.vertical, style.pad)
        .frame(minHeight: style.row)
        .overlay(alignment: .trailing) {
            Button { state.remove(todo.id, following: false) } label: {
                Image(systemName: "xmark").font(.system(size: 9, weight: .bold)).frame(width: 14, height: 14, alignment: .trailing).contentShape(Rectangle().inset(by: -4))
            }
            .buttonStyle(.plain)
            .foregroundStyle(style.faint)
            .opacity(hovers && !todo.isBlank ? 1 : 0)
            .accessibilityLabel("Delete")
        }
        .overlay(alignment: .bottom) {
            if style.isRuled, !isLast { Divider().padding(.leading, 24) }
        }
        .padding(.trailing, 16)
        .contentShape(Rectangle())
        .onHover { hovers = $0 }
        .padding(.trailing, -16)
    }

    @ViewBuilder private var words: some View {
        if todo.done {
            Text(todo.text)
                .font(style.font)
                .strikethrough(true, color: style.faint)
                .foregroundStyle(style.faint)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            TextField("To do", text: Binding(get: { todo.text }, set: { state.write($0, in: todo.id) }), prompt: Text(state.sheet.written.isEmpty ? "What's for today?" : " ").foregroundStyle(style.faint), axis: .vertical)
                .textFieldStyle(.plain)
                .font(style.font)
                .focused(focus, equals: .todo(todo.id))
                .onSubmit { state.enter(after: todo.id) }
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
