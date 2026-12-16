import SwiftUI

/// What the board shows: the app whose window moves, the words under its name, and the chosen block.
final class Face: ObservableObject {
    /// Whether Return places a window or chooses the area of a zone.
    enum Use { case place, choose }

    @Published var block: Block?
    @Published var words = ""
    /// Whether the page that names a new zone shows in place of the board.
    @Published var naming = false
    @Published var zoneName = ""
    let icon: NSImage?
    let name: String
    let cells: Cells
    let room: CGSize
    let use: Use
    let putsBack: Bool

    init(icon: NSImage?, name: String, cells: Cells, use: Use = .place, putsBack: Bool) {
        self.icon = icon
        self.name = name
        self.cells = cells
        self.use = use
        self.putsBack = putsBack
        room = cells.frame.size
    }
}

/// The look of a sheet of Openspot, in points: its width, corner, paddings and the strength of its fills.
enum Look {
    static let width: CGFloat = 289
    static let corner: CGFloat = 26
    static let padding: CGFloat = 13
    static let gap: CGFloat = 12
    static let head: CGFloat = 36
    static let pill: CGFloat = 22
    static let margin: CGFloat = 40
    static let row: CGFloat = 16
    static let rowGap: CGFloat = 8
    static let cellGap: CGFloat = 4
    static let cellCorner: CGFloat = 10
    static let move = Animation.easeOut(duration: 0.14)

    static func track(_ scheme: ColorScheme) -> Color { scheme == .dark ? .white.opacity(0.2) : .black.opacity(0.12) }

    static func sheet(_ room: CGSize) -> CGFloat { padding * 2 + head + gap + room.height + gap + row * 2 + rowGap }
}

/// The board: a glass sheet with the app and the cells, and the hint of its keys in a pill under it.
struct FaceView: View {
    @ObservedObject var face: Face
    let close: () -> Void
    let save: () -> Void
    let back: () -> Void
    @FocusState private var types: Bool
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(spacing: Look.gap) {
            VStack(spacing: Look.gap) {
                head
                if face.naming {
                    page
                } else {
                    CellsView(cells: face.cells)
                        .frame(width: face.room.width, height: face.room.height)
                        .background { Dots(block: face.block, columns: Board.columns, rows: Board.rows) }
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
            if let icon = face.icon {
                Image(nsImage: icon).resizable().frame(width: Look.head, height: Look.head)
            }
            VStack(alignment: .leading, spacing: 1) {
                Text(face.naming ? "Save Zone" : face.name).font(.system(size: 13, weight: .semibold)).foregroundStyle(.primary)
                Text(face.words).font(.system(size: 11)).foregroundStyle(.primary.opacity(0.7)).monospacedDigit().minimumScaleFactor(0.8)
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
            ZonePicture(block: face.block, size: CGSize(width: face.room.width / 2, height: face.room.height / 2))
            TextField("Name", text: $face.zoneName)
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
        .frame(width: face.room.width, height: face.room.height + Look.gap + Look.row * 2 + Look.rowGap)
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
            if face.naming {
                key("⏎", "Save")
                key("Esc", "Back")
            } else {
                key("⏎", face.use == .place ? "Place" : "Save")
                if face.use == .place { key("⌘S", "Save") }
                if face.putsBack { key("⌘Z", "Put Back") }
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

/// One dot for each cell, and the block as one shape under the dots it covers.
private struct Dots: View {
    let block: Block?
    let columns: Int
    let rows: Int

    var body: some View {
        GeometryReader { room in
            let whole = CGSize(width: room.size.width + Look.cellGap, height: room.size.height + Look.cellGap)
            if let block {
                RoundedRectangle(cornerRadius: Look.cellCorner, style: .continuous)
                    .fill(Color(nsColor: .controlAccentColor))
                    .frame(width: max(block.x.length * whole.width - Look.cellGap, 0), height: max(block.y.length * whole.height - Look.cellGap, 0))
                    .offset(x: block.x.start * whole.width, y: block.y.start * whole.height)
                    .animation(Look.move, value: [block.x.start, block.x.length, block.y.start, block.y.length])
                    .transition(.opacity)
            }
            ForEach(0..<columns * rows, id: \.self) { index in
                let x = (CGFloat(index % columns) + 0.5) / CGFloat(columns), y = (CGFloat(index / columns) + 0.5) / CGFloat(rows)
                let isIn = block.map { $0.x.holds(x) && $0.y.holds(y) } ?? false
                Circle()
                    .fill(isIn ? Color.white.opacity(0.95) : Color.primary.opacity(0.6))
                    .frame(width: 7, height: 7)
                    .scaleEffect(isIn ? 1 : 5 / 7)
                    .animation(Look.move, value: isIn)
                    .position(x: x * whole.width - Look.cellGap / 2, y: y * whole.height - Look.cellGap / 2)
            }
        }
        .animation(Look.move, value: block == nil)
    }
}

/// The zone on a small screen, as its icon shows it.
private struct ZonePicture: View {
    let block: Block?
    let size: CGSize
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let shape = RoundedRectangle(cornerRadius: Look.cellCorner, style: .continuous)
        ZStack(alignment: .topLeading) {
            shape.fill(Look.track(scheme))
            if let block {
                shape
                    .fill(Color(nsColor: .controlAccentColor))
                    .frame(width: size.width * block.x.length, height: size.height * block.y.length)
                    .offset(x: size.width * block.x.start, y: size.height * block.y.start)
            }
        }
        .frame(width: size.width, height: size.height)
    }
}

private struct CellsView: NSViewRepresentable {
    let cells: Cells

    func makeNSView(context: Context) -> Cells { cells }
    func updateNSView(_ view: Cells, context: Context) {}
}

private extension View {
    /// The glass of Openspot with its soft shadow, which stays outside the shape so the glass keeps its light.
    func raised(in shape: some Shape) -> some View {
        glassEffect(.regular, in: shape)
            .background {
                shape
                    .fill(.black.opacity(0.15))
                    .blur(radius: 12)
                    .mask { Rectangle().padding(-Look.margin).overlay { shape.blendMode(.destinationOut) }.compositingGroup() }
                    .allowsHitTesting(false)
            }
    }
}
