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
    static let cellGap: CGFloat = 4
    static let cellCorner: CGFloat = 10
    static let move = Animation.easeOut(duration: 0.14)

    static func fill(_ scheme: ColorScheme) -> Color { scheme == .dark ? .white.opacity(0.1) : .black.opacity(0.08) }
    static func track(_ scheme: ColorScheme) -> Color { scheme == .dark ? .white.opacity(0.2) : .black.opacity(0.12) }

    static func sheet(_ room: CGSize) -> CGFloat { padding * 2 + head + gap + room.height }
}

/// The board: a glass sheet with the app and the cells, and the hint of its keys in a pill under it.
struct FaceView: View {
    @ObservedObject var face: Face
    let close: () -> Void
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        VStack(spacing: Look.gap) {
            VStack(spacing: Look.gap) {
                head
                CellsView(cells: face.cells)
                    .frame(width: face.room.width, height: face.room.height)
                    .background { Tiles(block: face.block, columns: Board.columns, rows: Board.rows) }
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
                Text(face.words).font(.system(size: 11)).foregroundStyle(.primary.opacity(0.7)).monospacedDigit()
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
            .accessibilityLabel("Close")
        }
        .frame(height: Look.head)
    }

    private var hint: some View {
        HStack(spacing: 12) {
            key("⏎", "Place")
            key("⇧", "Size")
            key("⌥", "Move")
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

/// One tile for each cell, and the block as one shape over the tiles it covers.
private struct Tiles: View {
    let block: Block?
    let columns: Int
    let rows: Int
    @Environment(\.colorScheme) private var scheme

    private var shape: RoundedRectangle { RoundedRectangle(cornerRadius: Look.cellCorner, style: .continuous) }

    var body: some View {
        GeometryReader { room in
            let whole = CGSize(width: room.size.width + Look.cellGap, height: room.size.height + Look.cellGap)
            VStack(spacing: Look.cellGap) {
                ForEach(0..<rows, id: \.self) { _ in
                    HStack(spacing: Look.cellGap) {
                        ForEach(0..<columns, id: \.self) { _ in shape.fill(Look.fill(scheme)) }
                    }
                }
            }
            if let block {
                shape
                    .fill(Color(nsColor: .controlAccentColor))
                    .frame(width: max(block.x.length * whole.width - Look.cellGap, 0), height: max(block.y.length * whole.height - Look.cellGap, 0))
                    .offset(x: block.x.start * whole.width, y: block.y.start * whole.height)
                    .animation(Look.move, value: [block.x.start, block.x.length, block.y.start, block.y.length])
            }
        }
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
