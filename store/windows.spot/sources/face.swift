import SwiftUI

/// What the board shows: the app whose window moves, the words under its name, and the chosen block.
final class Face: ObservableObject {
    @Published var block: Block?
    @Published var words = ""
    let icon: NSImage?
    let name: String
    let cells: Cells
    let room: CGSize
    let putsBack: Bool

    init(icon: NSImage?, name: String, cells: Cells, putsBack: Bool) {
        self.icon = icon
        self.name = name
        self.cells = cells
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
    static let row: CGFloat = 22
    static let rowGap: CGFloat = 6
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
    let size: (WritableKeyPath<Block, Span>, CGFloat?) -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(spacing: Look.gap) {
            VStack(spacing: Look.gap) {
                head
                CellsView(cells: face.cells)
                    .frame(width: face.room.width, height: face.room.height)
                    .background { Dots(block: face.block, columns: Board.columns, rows: Board.rows) }
                VStack(spacing: Look.rowGap) {
                    Steps(name: "Width", key: "⇧↔", span: face.block?.x) { size(\.x, $0) }
                    Steps(name: "Height", key: "⇧↕", span: face.block?.y) { size(\.y, $0) }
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
                Text(face.name).font(.system(size: 13, weight: .semibold)).foregroundStyle(.primary)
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

    private var hint: some View {
        HStack(spacing: 12) {
            key("⏎", "Place")
            if face.putsBack { key("⌘Z", "Put Back") }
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
            }
            ForEach(0..<columns * rows, id: \.self) { index in
                let x = (CGFloat(index % columns) + 0.5) / CGFloat(columns), y = (CGFloat(index / columns) + 0.5) / CGFloat(rows)
                let isIn = block.map { $0.x.holds(x) && $0.y.holds(y) } ?? false
                Circle()
                    .fill(isIn ? AnyShapeStyle(.white.opacity(0.95)) : AnyShapeStyle(.primary.opacity(0.6)))
                    .frame(width: isIn ? 7 : 5, height: isIn ? 7 : 5)
                    .position(x: x * whole.width - Look.cellGap / 2, y: y * whole.height - Look.cellGap / 2)
            }
        }
    }
}

/// The steps of one side of the block, with the one it has lit. `Keep` is the window's own length.
private struct Steps: View {
    let name: String
    let key: String
    let span: Span?
    let choose: (CGFloat?) -> Void
    @Environment(\.colorScheme) private var scheme

    private static let parts = Array(zip(["¼", "⅓", "½", "⅔", "¾", "Full"], Span.lengths))

    var body: some View {
        HStack(spacing: 0) {
            Text(name)
            Spacer(minLength: 4)
            Text(key).foregroundStyle(.primary.opacity(0.5)).padding(.trailing, 6)
            HStack(spacing: 0) {
                step("Keep", width: 34, isLit: span?.isOwn == true) { choose(nil) }
                ForEach(Self.parts, id: \.0) { part in
                    step(part.0, width: part.0.count > 1 ? 30 : 23, isLit: span?.isStep(part.1) == true) { choose(part.1) }
                }
            }
            .background(Look.track(scheme), in: Capsule())
        }
        .font(.system(size: 11))
        .frame(height: Look.row)
    }

    private func step(_ words: String, width: CGFloat, isLit: Bool, press: @escaping () -> Void) -> some View {
        Button(action: press) {
            Text(words)
                .foregroundStyle(isLit ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
                .frame(width: width, height: Look.row)
                .background(isLit ? Color(nsColor: .controlAccentColor) : .clear, in: Capsule())
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .focusable(false)
        .accessibilityLabel("\(name) \(words)")
        .accessibilityAddTraits(isLit ? .isSelected : [])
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
