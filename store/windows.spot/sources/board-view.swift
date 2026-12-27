import SwiftUI

/// The board: a glass sheet with the app and the cells, and the hint of its keys in a pill under it.
struct BoardView: View {
    @ObservedObject var state: BoardState
    let close: () -> Void
    let save: () -> Void
    let back: () -> Void
    @FocusState private var types: Bool
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(spacing: Look.gap) {
            VStack(spacing: Look.gap) {
                head
                if state.naming {
                    page
                } else {
                    PointerGridView(grid: state.grid)
                        .frame(width: state.room.width, height: state.room.height)
                        .background { Dots(area: state.area, columns: Board.columns, rows: Board.rows) }
                    keys
                }
            }
            .padding(Look.padding)
            .frame(width: Look.width)
            .raised(in: RoundedRectangle(cornerRadius: Look.corner, style: .continuous))
            hint
        }
        .padding(Look.margin)
    }

    private var head: some View {
        HStack(spacing: 8) {
            if let icon = state.icon {
                Image(nsImage: icon).resizable().frame(width: Look.head, height: Look.head)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(state.naming ? "Save Zone" : state.name).font(.system(size: 13, weight: .semibold)).foregroundStyle(.primary)
                Text(state.words).font(.system(size: 11)).foregroundStyle(.primary.opacity(0.7)).monospacedDigit().minimumScaleFactor(0.8)
            }
            .lineLimit(1)
            Spacer(minLength: 0)
            Button(action: close) {
                Image(systemName: "xmark")
                    .font(.system(size: 12, weight: .semibold))
                    .frame(width: Look.head, height: Look.head)
                    .background(Look.track(scheme), in: Circle())
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .focusable(false)
            .accessibilityLabel("Close")
        }
        .frame(height: Look.head)
    }

    /// The page of a new zone: its picture, its name and what comes next, as tall as the board.
    private var page: some View {
        VStack(spacing: Look.gap) {
            ZonePicture(area: state.area, size: CGSize(width: state.room.width / 2, height: state.room.height / 2))
            TextField("Name", text: $state.zoneName)
                .textFieldStyle(.plain)
                .font(.system(size: 13))
                .focused($types)
                .onSubmit(save)
                .onExitCommand(perform: back)
                .padding(.horizontal, Look.padding)
                .frame(height: Look.head)
                .background(Look.track(scheme), in: RoundedRectangle(cornerRadius: Look.corner - Look.padding, style: .continuous))
            Text("Name the zone and press Return.\nOpenspot then asks for its shortcut.")
                .font(.system(size: 11))
                .foregroundStyle(.primary.opacity(0.7))
                .multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true)
        }
        .frame(width: state.room.width, height: state.room.height + Look.gap + Look.row * 2 + Look.rowGap)
        .onAppear { types = true }
    }

    private var keys: some View {
        Grid(alignment: .leading, horizontalSpacing: 14, verticalSpacing: Look.rowGap) {
            GridRow {
                key("Arrows", "Position")
                key("⇧ Arrows", "Size")
            }
            GridRow {
                key("Drag", "Select a zone")
                key("⌥ Arrows", "Keep size")
            }
        }
        .font(.system(size: 11))
        .frame(maxWidth: .infinity)
    }

    private var hint: some View {
        HStack(spacing: 12) {
            if state.naming {
                key("⏎", "Save")
                key("Esc", "Back")
            } else {
                switch state.purpose {
                case .place(let before):
                    key("⏎", "Place")
                    key("⌘S", "Save")
                    if before != nil { key("⌘Z", "Put Back") }
                case .choose:
                    key("⏎", "Save")
                }
            }
        }
        .font(.system(size: 11))
        .fixedSize()
        .padding(.leading, 3)
        .padding(.trailing, 10)
        .frame(height: Look.pill)
        .raised(in: Capsule())
    }

    private func key(_ key: String, _ words: String) -> some View {
        HStack(spacing: 4) {
            Text(key)
                .padding(.horizontal, 5)
                .frame(height: 16)
                .background(Look.track(scheme), in: Capsule())
            Text(words)
        }
    }
}

/// One dot for each cell, and the area as one shape under the dots it covers.
private struct Dots: View {
    let area: Area?
    let columns: Int
    let rows: Int

    var body: some View {
        GeometryReader { room in
            let whole = CGSize(width: room.size.width + Look.cellGap, height: room.size.height + Look.cellGap)
            if let area {
                RoundedRectangle(cornerRadius: Look.cellCorner, style: .continuous)
                    .fill(Color(nsColor: .controlAccentColor))
                    .frame(width: max(area.x.length * whole.width - Look.cellGap, 0), height: max(area.y.length * whole.height - Look.cellGap, 0))
                    .offset(x: area.x.start * whole.width, y: area.y.start * whole.height)
                    .animation(Look.move, value: [area.x.start, area.x.length, area.y.start, area.y.length])
                    .transition(.opacity)
            }
            ForEach(0..<columns * rows, id: \.self) { index in
                let x = (CGFloat(index % columns) + 0.5) / CGFloat(columns), y = (CGFloat(index / columns) + 0.5) / CGFloat(rows)
                let isIn = area.map { $0.x.holds(x) && $0.y.holds(y) } ?? false
                Circle()
                    .fill(isIn ? Color.white.opacity(0.95) : Color.primary.opacity(0.6))
                    .frame(width: 7, height: 7)
                    .scaleEffect(isIn ? 1 : 5 / 7)
                    .animation(Look.move, value: isIn)
                    .position(x: x * whole.width - Look.cellGap / 2, y: y * whole.height - Look.cellGap / 2)
            }
        }
        .animation(Look.move, value: area == nil)
    }
}

/// The zone on a small screen, as its icon shows it.
private struct ZonePicture: View {
    let area: Area?
    let size: CGSize
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Look.cellCorner, style: .continuous)
        ZStack(alignment: .topLeading) {
            shape.fill(Look.track(scheme))
            if let area {
                shape
                    .fill(Color(nsColor: .controlAccentColor))
                    .frame(width: size.width * area.x.length, height: size.height * area.y.length)
                    .offset(x: size.width * area.x.start, y: size.height * area.y.start)
            }
        }
        .frame(width: size.width, height: size.height)
    }
}

private struct PointerGridView: NSViewRepresentable {
    let grid: PointerGrid

    func makeNSView(context: Context) -> PointerGrid { grid }
    func updateNSView(_ view: PointerGrid, context: Context) {}
}

private extension View {
    /// The glass of Openspot with its soft shadow, which stays outside the shape so the glass keeps its light.
    func raised(in shape: some Shape) -> some View {
        glass(in: shape)
            .background {
                shape
                    .fill(.black.opacity(0.15))
                    .blur(radius: 12)
                    .mask { Rectangle().padding(-Look.margin).overlay { shape.blendMode(.destinationOut) }.compositingGroup() }
                    .allowsHitTesting(false)
            }
    }

    /// System glass, or a frosted material with a thin rim on macOS 15, which has no glass.
    func glass(in shape: some Shape) -> some View {
        if #available(macOS 26.0, *) {
            return glassEffect(.regular, in: shape)
        }
        return background { shape.fill(.regularMaterial).overlay { shape.stroke(.primary.opacity(0.1), lineWidth: 0.5) } }
    }
}
