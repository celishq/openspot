import SwiftUI

/// One line: its box, its words and, under the pointer, the cross that takes it away.
struct TodoView: View {
    let todo: Todo
    let style: Style
    let state: SheetState
    var focus: FocusState<SheetState.Focus?>.Binding
    @State private var hovers = false

    /// How far the box and the cross reach past the line.
    private static let reach: CGFloat = 16

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 9) {
            TickBox(done: todo.done, box: style.box, ink: style.tick, seed: todo.id)
                .frame(width: 15, height: 15)
                .alignmentGuide(.firstTextBaseline) { $0[.bottom] - 2.5 }
                .accessibilityHidden(true)
            words.padding(.trailing, 14)
        }
        .padding(.vertical, style.pad)
        .frame(minHeight: style.row)
        .overlay(alignment: .leading) { tick }
        .overlay(alignment: .trailingFirstTextBaseline) {
            Button { state.remove(todo.id) } label: {
                Image(systemName: "xmark").font(.system(size: 9, weight: .bold)).frame(width: 14, height: 14, alignment: .trailing).contentShape(Rectangle().inset(by: -4))
            }
            .buttonStyle(.plain)
            .alignmentGuide(.firstTextBaseline) { $0[.bottom] - 2 }
            .foregroundStyle(style.faint)
            .opacity(hovers && !todo.isBlank ? 1 : 0)
            .accessibilityLabel("Delete")
        }
        .padding(.horizontal, Self.reach)
        .contentShape(Rectangle())
        .onHover { hovers = $0 }
        .padding(.horizontal, -Self.reach)
    }

    /// The button of the box: all the room beside the words, as high as the line, since the box alone is hard to hit.
    private var tick: some View {
        Button { state.tick(todo.id) } label: { Color.clear.contentShape(Rectangle()) }
            .buttonStyle(.plain)
            .frame(width: Self.reach + 22)
            .padding(.leading, -Self.reach)
            .accessibilityLabel(todo.done ? "Done" : "To do")
    }

    /// The words, as tall as their text. A field measures itself 4 points narrower than it draws, so words that just fit
    /// its width would else take one line too many.
    private var words: some View {
        Text(todo.text.isEmpty ? " " : todo.text)
            .opacity(0)
            .accessibilityHidden(true)
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .overlay(alignment: .topLeading) { field }
            .overlay {
                Strike(text: todo.text, font: style.font).trim(from: 0, to: todo.done ? 1 : 0).stroke(style.faint, lineWidth: 1).allowsHitTesting(false)
            }
            .font(Font(style.font))
    }

    private var field: some View {
        TextField("To do", text: Binding(get: { todo.text }, set: { state.write($0, in: todo.id) }), prompt: Text(state.sheet.written.isEmpty ? "What's for today?" : " ").foregroundStyle(style.faint), axis: .vertical)
            .textFieldStyle(.plain)
            .foregroundStyle(todo.done ? style.faint : style.ink)
            .focused(focus, equals: .todo(todo.id))
    }
}
