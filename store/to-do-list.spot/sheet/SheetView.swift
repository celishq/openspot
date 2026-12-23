import SwiftUI

/// One sheet: its material, its name and its to-dos, with room around it for its shadow.
struct SheetView: View {
    @Bindable var state: SheetState
    var sized: (CGSize) -> Void = { _ in }
    @FocusState private var focus: Caret.Focus?
    @State private var hovers = false
    @Environment(\.colorScheme) private var scheme

    static let margin: CGFloat = 36

    private var style: Style { state.style(dark: scheme == .dark) }

    var body: some View {
        VStack(spacing: 0) {
            if case .page(let shade) = style.head {
                CalendarHead(day: state.sheet.made, shade: shade).frame(minWidth: 0, idealWidth: style.width, maxWidth: .infinity)
            }
            VStack(alignment: .leading, spacing: 0) {
                Group {
                    head
                    if style.hasMeter { Meter(done: state.sheet.doneCount, of: state.sheet.written.count, ink: style.ink).padding(.top, 12) }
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
        .onChange(of: state.caret.focus) { _, next in if focus != next { focus = next } }
        .onChange(of: focus) { _, next in
            guard state.caret.hear(next) else { return }
            DispatchQueue.main.async { focus = state.caret.focus }
        }
    }

    @ViewBuilder private var head: some View {
        switch style.head {
        case .name: name.padding(.trailing, 34 + style.tools.width)
        case .page: Text(state.sheet.weekday()).font(style.titleFont).frame(maxWidth: .infinity)
        case .titleBar: TitleBar { state.tell(.delete) } name: { name.padding(.trailing, 20) }.padding(.leading, -3)
        }
    }

    private var name: some View { NameField(state: state, style: style, focus: $focus) }

    /// The width of the to-dos, in one column.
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
            if !style.head.holdsDelete {
                Button { state.tell(.delete) } label: { Image(systemName: "trash").frame(width: 26, height: 26).contentShape(Rectangle()) }
                    .buttonStyle(.plain)
                    .help("Delete sheet")
                    .accessibilityLabel("Delete sheet")
            }
        }
        .font(.system(size: 12, weight: .semibold))
        .foregroundStyle((style.toolInk ?? style.ink).opacity(hovers ? 0.85 : style.toolRest))
        .padding(.top, style.tools.height)
        .padding(.trailing, style.tools.width)
        .animation(.easeOut(duration: 0.15), value: hovers)
    }
}
