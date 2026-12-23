import SwiftUI

/// One sheet: its material, its name and its lines, with room around it for its shadow.
struct SheetView: View {
    @Bindable var state: SheetState
    var sized: (CGSize) -> Void = { _ in }
    @FocusState private var focus: SheetState.Focus?
    @State private var hovers = false
    @Environment(\.colorScheme) private var scheme

    static let margin: CGFloat = 36

    private var style: Style { state.look.style(dark: scheme == .dark) }

    var body: some View {
        VStack(spacing: 0) {
            if let top = style.top { top(state.sheet.made).frame(minWidth: 0, idealWidth: style.width, maxWidth: .infinity) }
            VStack(alignment: .leading, spacing: 0) {
                Group {
                    head
                    if style.count == .meter { Meter(done: state.sheet.doneCount, of: state.sheet.written.count, ink: style.ink).padding(.top, 12) }
                }
                .frame(minWidth: 0, idealWidth: column, maxWidth: .infinity)
                todos.padding(.top, style.gap)
                Spacer(minLength: 0)
            }
            .padding(style.insets)
        }
        .frame(minHeight: style.minHeight, alignment: .top)
        .background { Color.clear.contentShape(Rectangle()).onTapGesture(perform: state.writeAtEnd) }
        .background { style.material.allowsHitTesting(false) }
        .overlay(alignment: .topTrailing) { tools }
        .contextMenu { SheetMenu(state: state) }
        .onHover { hovers = $0 }
        .foregroundStyle(style.ink)
        .tint(style.tick)
        .fixedSize()
        .padding(Self.margin)
        .onGeometryChange(for: CGSize.self) { $0.size } action: { sized($0) }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onChange(of: state.focus) { _, next in if focus != next { focus = next } }
        .onChange(of: focus) { _, next in
            guard state.hear(next) else { return }
            DispatchQueue.main.async { focus = state.focus }
        }
    }

    private var head: some View {
        HStack(spacing: 6) {
            if state.look.isPage {
                Text(state.sheet.weekday()).font(style.titleFont).foregroundStyle(style.titleInk ?? style.ink).frame(maxWidth: .infinity)
            } else {
                NameField(state: state, style: style, focus: $focus).padding(.trailing, style.count == .left ? 0 : 28 + style.tools.width)
            }
            if style.count == .left { left }
        }
    }

    /// How many lines wait, in words, since a bare number could be the lines that are done. It lies where + and the trash
    /// show under the pointer.
    private var left: some View {
        Text("\(state.sheet.written.count - state.sheet.doneCount) left")
            .font(.system(size: 13))
            .monospacedDigit()
            .foregroundStyle(style.faint)
            .contentTransition(.numericText())
            .fixedSize()
            .frame(width: 48, alignment: .trailing)
            .opacity(hovers || state.sheet.written.isEmpty ? 0 : 1)
            .allowsHitTesting(false)
    }

    /// The width of the lines, in one column.
    private var column: CGFloat { style.width - style.insets.leading - style.insets.trailing }

    private var todos: some View {
        Columns(width: column, gap: 22, tallest: state.tallest - style.chrome) {
            ForEach(state.shown) { todo in
                TodoView(todo: todo, style: style, state: state, focus: $focus)
                    .transition(.opacity)
            }
        }
    }

    private var tools: some View {
        HStack(spacing: 0) {
            Button { state.tell(.add) } label: { Image(systemName: "plus").frame(width: 26, height: 26).contentShape(Rectangle()) }
                .buttonStyle(.plain)
                .help("New sheet, ⌘N")
                .accessibilityLabel("New sheet")
            Button { state.tell(.throwAway) } label: { Image(systemName: "trash").frame(width: 26, height: 26).contentShape(Rectangle()) }
                .buttonStyle(.plain)
                .help("Throw away")
                .accessibilityLabel("Throw away")
        }
        .font(.system(size: 12, weight: .semibold))
        .foregroundStyle((style.toolInk ?? style.titleInk ?? style.ink).opacity(hovers ? 0.85 : style.toolRest))
        .padding(.top, style.tools.height)
        .padding(.trailing, style.tools.width)
        .animation(.easeOut(duration: 0.15), value: hovers)
    }
}

/// The acts on a whole sheet.
struct SheetMenu: View {
    let state: SheetState

    var body: some View {
        Button("New Sheet", systemImage: "plus") { state.tell(.add) }
        Button("Throw Away", systemImage: "trash", role: .destructive) { state.tell(.throwAway) }
    }
}
