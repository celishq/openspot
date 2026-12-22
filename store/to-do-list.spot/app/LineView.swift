import SwiftUI

/// One line: its box, its words and, under the pointer, the cross that takes it away.
struct LineView: View {
    let line: Line
    let isLast: Bool
    let style: Style
    let look: Look
    let page: Page
    var focus: FocusState<Page.Focus?>.Binding
    @State private var hovers = false

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 9) {
            Button { line.isBlank ? page.writeAtEnd() : page.tick(line.id) } label: {
                TickBox(done: line.done, box: style.box, ink: style.tick, seed: line.id)
                    .opacity(line.isBlank ? 0.35 : 1)
                    .frame(width: 15, height: 15)
                    .contentShape(Rectangle().inset(by: -8))
            }
            .buttonStyle(.plain)
            .alignmentGuide(.firstTextBaseline) { $0[.bottom] - 2.5 }
            .accessibilityLabel(line.done ? "Done" : "To do")
            words.padding(.trailing, 14)
        }
        .padding(.vertical, style.pad)
        .frame(minHeight: style.row)
        .overlay(alignment: .trailing) {
            Button { page.remove(line.id, following: false) } label: {
                Image(systemName: "xmark").font(.system(size: 9, weight: .bold)).frame(width: 14, height: 14, alignment: .trailing).contentShape(Rectangle().inset(by: -4))
            }
            .buttonStyle(.plain)
            .foregroundStyle(style.faint)
            .opacity(hovers && !line.isBlank ? 1 : 0)
            .accessibilityLabel("Delete")
        }
        .overlay(alignment: .bottom) {
            if look == .macos, !isLast { Divider().padding(.leading, 24) }
        }
        .padding(.trailing, 16)
        .contentShape(Rectangle())
        .onHover { hovers = $0 }
        .padding(.trailing, -16)
    }

    @ViewBuilder private var words: some View {
        if line.done {
            Text(line.text)
                .font(style.font)
                .strikethrough(true, color: style.faint)
                .foregroundStyle(style.faint)
                .frame(maxWidth: .infinity, alignment: .leading)
        } else {
            TextField("To do", text: Binding(get: { line.text }, set: { page.write($0, in: line.id) }), prompt: Text(page.note.written.isEmpty ? "What's for today?" : " ").foregroundStyle(style.faint), axis: .vertical)
                .textFieldStyle(.plain)
                .font(style.font)
                .focused(focus, equals: .line(line.id))
                .onSubmit { page.enter(after: line.id) }
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

/// The mark before a line, in the hand of its look.
struct TickBox: View {
    let done: Bool
    let box: Style.Box
    let ink: Color
    let seed: UUID

    var body: some View {
        switch box {
        case .square:
            ZStack {
                Wobble(seed: seed.hashed).stroke(ink.opacity(0.75), style: StrokeStyle(lineWidth: 1.3, lineCap: .round, lineJoin: .round))
                Check().trim(from: 0, to: done ? 1 : 0).stroke(ink, style: StrokeStyle(lineWidth: 2, lineCap: .round, lineJoin: .round)).padding(-2).offset(x: 2, y: -2)
            }
            .frame(width: 13, height: 13)
        case .ring:
            ZStack {
                Circle().strokeBorder(done ? ink : Color.secondary.opacity(0.7), lineWidth: 1.3)
                Circle().fill(ink).padding(3).scaleEffect(done ? 1 : 0.01)
            }
        case .disc:
            ZStack {
                Circle().strokeBorder(ink.opacity(0.45), lineWidth: 1.4)
                Circle().fill(ink).scaleEffect(done ? 1 : 0.01)
                Check().trim(from: 0, to: done ? 1 : 0).stroke(style: StrokeStyle(lineWidth: 1.8, lineCap: .round, lineJoin: .round)).blendMode(.destinationOut).padding(4)
            }
            .compositingGroup()
        }
    }
}

private extension UUID {
    /// The same number for the same line at each start.
    var hashed: UInt64 { UInt64(uuid.0) << 16 | UInt64(uuid.5) << 8 | UInt64(uuid.11) }
}
