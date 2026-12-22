import SwiftUI

/// One sheet: its material, its name and its lines, with room around it for its shadow.
struct SheetView: View {
    @Bindable var page: Page
    var sized: (CGSize) -> Void = { _ in }
    @FocusState private var focus: Page.Focus?
    @State private var hovers = false
    @Environment(\.colorScheme) private var scheme

    static let margin: CGFloat = 36

    private var look: Look { page.look }
    private var style: Style { Style.of(look, dark: scheme == .dark) }

    var body: some View {
        VStack(spacing: 0) {
            if look == .calendar { CalendarHead(day: page.note.made).frame(minWidth: 0, idealWidth: style.width, maxWidth: .infinity) }
            VStack(alignment: .leading, spacing: 0) {
                Group {
                    head
                    if look == .openspot { Meter(done: page.note.doneCount, of: page.note.written.count, ink: style.ink).padding(.top, 8) }
                }
                .frame(minWidth: 0, idealWidth: column, maxWidth: .infinity)
                lines.padding(.top, style.gap)
                Spacer(minLength: 0)
            }
            .padding(style.insets)
        }
        .frame(minHeight: style.minHeight, alignment: .top)
        .background { Color.clear.contentShape(Rectangle()).onTapGesture(perform: page.writeAtEnd) }
        .background { Material(look: look, dark: scheme == .dark).allowsHitTesting(false) }
        .overlay(alignment: .topTrailing) { tools }
        .contextMenu { SheetMenu(page: page) }
        .onHover { hovers = $0 }
        .foregroundStyle(style.ink)
        .tint(style.tick)
        .fixedSize()
        .padding(Self.margin)
        .onGeometryChange(for: CGSize.self) { $0.size } action: { sized($0) }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
        .onChange(of: page.focus) { _, next in
            guard focus != next else { return }
            focus = next
            if case .line = next { DispatchQueue.main.async(execute: page.entered) }
        }
        .onChange(of: focus) { _, next in if page.focus != next { page.focus = next } }
    }

    private var head: some View {
        HStack(spacing: 6) {
            TextField("Name", text: Binding(get: { page.note.title }, set: { page.rename($0) }), prompt: Text(" "))
                .textFieldStyle(.plain)
                .font(style.titleFont)
                .foregroundStyle(style.titleInk ?? style.ink)
                .multilineTextAlignment(style.titleAlignment)
                .focused($focus, equals: .title)
                .onSubmit(page.writeAtEnd)
                .background(alignment: style.titleAlignment == .center ? .center : .leading) {
                    if page.note.title.isEmpty {
                        Text(look == .calendar ? page.note.weekday() : page.note.date())
                            .font(style.titleFont)
                            .foregroundStyle(style.titleInk ?? style.ink)
                            .opacity(focus == .title ? 0.35 : 1)
                            .lineLimit(1)
                            .fixedSize()
                    }
                }
                .padding(.trailing, style.titleAlignment == .leading ? 34 : 0)
            if look == .macos {
                Text("\(page.note.written.count - page.note.doneCount)")
                    .font(.system(size: 22, weight: .bold, design: .rounded))
                    .contentTransition(.numericText())
                    .opacity(hovers ? 0 : 1)
            }
        }
    }

    /// The width of the lines, in one column.
    private var column: CGFloat { style.width - style.insets.leading - style.insets.trailing }

    private var lines: some View {
        Columns(width: column, gap: 22, tallest: page.tallest - style.chrome) {
            ForEach(page.note.lines) { line in
                LineView(line: line, isLast: line.id == page.note.lines.last?.id, style: style, look: look, page: page, focus: $focus)
                    .transition(.opacity)
            }
        }
    }

    private var tools: some View {
        HStack(spacing: 0) {
            Button { page.add() } label: { Image(systemName: "plus").frame(width: 26, height: 26).contentShape(Rectangle()) }
                .buttonStyle(.plain)
                .help("New sheet, ⌘N")
                .accessibilityLabel("New sheet")
            Button { page.throwAway() } label: { Image(systemName: "trash").frame(width: 26, height: 26).contentShape(Rectangle()) }
                .buttonStyle(.plain)
                .help("Throw away")
                .accessibilityLabel("Throw away")
        }
        .font(.system(size: 12, weight: .semibold))
        .foregroundStyle((look == .calendar ? Color.white : style.titleInk ?? style.ink).opacity(hovers ? 0.85 : look == .macos ? 0 : 0.4))
        .padding(.top, 6)
        .padding(.trailing, 6)
        .animation(.easeOut(duration: 0.15), value: hovers)
    }
}

/// The acts on a whole sheet.
struct SheetMenu: View {
    let page: Page

    var body: some View {
        Button("New Sheet", systemImage: "plus") { page.add() }
        Button("Throw Away", systemImage: "trash", role: .destructive) { page.throwAway() }
    }
}
